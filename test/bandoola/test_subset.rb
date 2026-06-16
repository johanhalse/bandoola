require "test_helper"

module Bandoola
  class TestSubset < Minitest::Test
    TTF = File.expand_path("../fixtures/roboto.ttf", __dir__)

    def setup
      @data = File.binread(TTF)
      @ttf = Bandoola::TrueTypeFont.new(@data)
    end

    # Minimal sfnt table directory: tag => [offset, length].
    def directory(sfnt)
      count = (sfnt.getbyte(4) << 8) | sfnt.getbyte(5)
      count.times.to_h do |i|
        entry = 12 + (i * 16)
        [sfnt[entry, 4], [u32(sfnt, entry + 8), u32(sfnt, entry + 12)]]
      end
    end

    def u16(string, offset)
      (string.getbyte(offset) << 8) | string.getbyte(offset + 1)
    end

    def u32(string, offset)
      (u16(string, offset) << 16) | u16(string, offset + 2)
    end

    def test_subset_keeps_the_glyf_tables_and_drops_the_rest
      glyphs = "AäП".chars.map { |char| @ttf.glyph(char.ord) }
      tables = directory(Bandoola::TrueTypeSubset.sparse(@data, glyphs)).keys

      assert_includes tables, "glyf"
      assert_includes tables, "loca"
      assert_includes tables, "hmtx"
      # Tables Identity-H addressing never reads are dropped.
      refute_includes tables, "cmap"
      refute_includes tables, "post"
      refute_includes tables, "GPOS"
    end

    def test_subset_preserves_used_glyph_outlines_and_empties_the_rest
      glyphs = "AägП".chars.map { |char| @ttf.glyph(char.ord) }
      subset = Bandoola::TrueTypeSubset.sparse(@data, glyphs)

      glyphs.each do |glyph|
        assert_equal original_outline(glyph), subset_outline(subset, glyph),
                     "glyph #{glyph} outline not preserved"
      end

      # A glyph that was not used is now a zero-length entry.
      unused = 1300 # within Roboto's glyph count, not one of the used glyphs
      start, stop = subset_glyph_range(subset, unused)
      assert_equal start, stop
    end

    def test_subset_has_a_valid_checksum_adjustment
      subset = Bandoola::TrueTypeSubset.sparse(@data, [@ttf.glyph("A".ord)])
      head = directory(subset)["head"][0]

      zeroed = subset.dup
      zeroed[head + 8, 4] = "\x00\x00\x00\x00".b
      expected = (0xB1B0_AFBA - (zeroed.unpack("N*").sum & 0xFFFF_FFFF)) & 0xFFFF_FFFF

      assert_equal expected, u32(subset, head + 8)
    end

    def test_compact_renumbers_glyphs_into_a_dense_range
      # Order: .notdef, then a composite (ä) and a simple glyph.
      order = [0, @ttf.glyph("ä".ord), @ttf.glyph("g".ord)]
      subset = Bandoola::TrueTypeSubset.compact(@data, order)
      dir = directory(subset)

      # numGlyphs shrinks to the kept glyphs (the few we asked for, plus any
      # composite components), not the font's 12k.
      num_glyphs = u16(subset, dir["maxp"][0] + 4)
      assert_operator num_glyphs, :<, 20
      # loca has numGlyphs+1 entries (long format), so it is tiny now.
      assert_equal (num_glyphs + 1) * 4, dir["loca"][1]
    end

    def test_compact_remaps_composite_component_ids_within_range
      order = [0, @ttf.glyph("ä".ord)] # ä is typically a composite (a + diaeresis)
      subset = Bandoola::TrueTypeSubset.compact(@data, order)
      dir = directory(subset)
      num_glyphs = u16(subset, dir["maxp"][0] + 4)

      # Glyph 1 (ä) is composite; every component id it references must point
      # inside the subset, i.e. it was remapped to the new numbering.
      component_ids(subset, dir, 1).each do |id|
        assert_operator id, :<, num_glyphs, "composite component #{id} out of range"
      end
    end

    class CompactView < Bandoola::View
      register_font :roboto, TTF
      def view_template = text(class: "font-roboto") { "Hej" }
    end

    class SparseView < Bandoola::View
      compact_fonts false
      register_font :roboto, TTF
      def view_template = text(class: "font-roboto") { "Hej" }
    end

    def test_compact_is_the_default_and_far_smaller_than_sparse
      compact = embedded_size(CompactView.new)
      sparse = embedded_size(SparseView.new)

      assert_operator compact, :<, @data.bytesize / 10 # a fraction of the whole font
      assert_operator compact, :<, sparse # compaction beats keeping glyph ids
    end

    private

    def embedded_size(view)
      view.render
      view.contents[%r{/Length1 (\d+)}, 1].to_i
    end

    # Component glyph ids referenced by a composite glyph in a (long-loca) sfnt.
    def component_ids(sfnt, dir, glyph)
      loca = dir["loca"][0]
      base = dir["glyf"][0] + u32(sfnt, loca + (glyph * 4))
      return [] unless u16(sfnt, base) >= 0x8000 # numberOfContours < 0 => composite

      ids = []
      position = base + 10
      loop do
        flags = u16(sfnt, position)
        ids << u16(sfnt, position + 2)
        words = flags.nobits?(0x0001) ? 2 : 4
        position += 4 + words + component_scale_size(flags)
        break if flags.nobits?(0x0020)
      end
      ids
    end

    def component_scale_size(flags)
      return 2 if flags.anybits?(0x0008) # single scale
      return 4 if flags.anybits?(0x0040) # x and y scale
      return 8 if flags.anybits?(0x0080) # 2x2 transform

      0
    end

    # The raw glyph outline bytes from the original font (handles short/long loca).
    def original_outline(glyph)
      dir = directory(@data)
      long = u16(@data, dir["head"][0] + 50) == 1
      locate = lambda do |index|
        long ? u32(@data, dir["loca"][0] + (index * 4)) : u16(@data, dir["loca"][0] + (index * 2)) * 2
      end
      @data[dir["glyf"][0] + locate.call(glyph), locate.call(glyph + 1) - locate.call(glyph)]
    end

    # The outline from the subset, trimmed to the original length (the subset may
    # pad each glyph to a 4-byte boundary).
    def subset_outline(subset, glyph)
      start, stop = subset_glyph_range(subset, glyph)
      dir = directory(subset)
      subset[dir["glyf"][0] + start, stop - start][0, original_outline(glyph).bytesize]
    end

    def subset_glyph_range(subset, glyph)
      loca = directory(subset)["loca"][0] # subset loca is always long format
      [u32(subset, loca + (glyph * 4)), u32(subset, loca + ((glyph + 1) * 4))]
    end
  end
end
