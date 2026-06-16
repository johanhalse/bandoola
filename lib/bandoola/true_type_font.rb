module Bandoola
  # A minimal TrueType font reader: enough to embed the font in a PDF and look
  # up the metrics PDF needs. It parses the table directory and the head/hhea/
  # maxp/hmtx/cmap/post/OS2/name tables — not the glyph outlines, which travel
  # to the viewer untouched inside the embedded font file.
  #
  # Metrics are scaled to PDF glyph space (1000 units per em). Character codes
  # are treated as Unicode (Latin-1 for 0..255), resolved to glyphs through a
  # format-4 Unicode cmap subtable.
  class TrueTypeFont
    # A right-leaning slant for fonts flagged italic whose post table doesn't
    # report an angle (common in variable fonts, where the slant is in the
    # variation data). PDF measures the angle counter-clockwise from vertical.
    DEFAULT_ITALIC_ANGLE = -12

    def self.load(path)
      new(File.binread(path))
    end

    def initialize(data)
      @data = data
      @tables = read_directory
      read_head
      read_hhea
      @num_glyphs = u16(table_offset("maxp") + 4)
      read_cmap
    end

    attr_reader :data, :ascent, :descent, :cap_height, :font_bbox, :italic_angle

    # The glyph index for a Unicode code point (0 = .notdef / missing).
    def glyph(codepoint)
      glyph_for(codepoint)
    end

    # The advance width (in 1000-unit em) of a glyph index.
    def glyph_width(glyph)
      index = glyph < @num_hmetrics ? glyph : @num_hmetrics - 1
      scale(u16(table_offset("hmtx") + (index * 4)))
    end

    # The advance width (in 1000-unit em) of a character code.
    def width(codepoint)
      glyph_width(glyph(codepoint))
    end

    def widths(first, last)
      (first..last).map { |code| width(code) }
    end

    # A PDF/PostScript-safe BaseFont name, from the font's name table.
    def postscript_name
      @postscript_name ||= read_postscript_name
    end

    # FontDescriptor flags: 32 = Nonsymbolic (uses a standard Latin set), plus
    # 64 if the font is italic.
    def flags
      @italic ? 96 : 32
    end

    private

    def read_directory
      tables = {}
      u16(4).times do |i|
        entry = 12 + (i * 16)
        tables[@data[entry, 4]] = u32(entry + 8)
      end
      tables
    end

    def table_offset(tag)
      @tables.fetch(tag) { raise Error, "TrueType font missing #{tag} table" }
    end

    def read_head
      offset = table_offset("head")
      @units_per_em = u16(offset + 18)
      @font_bbox = [offset + 36, offset + 38, offset + 40, offset + 42].map { |pos| scale(i16(pos)) }
      @italic = u16(offset + 44).anybits?(0x0002) || os2_italic? # head.macStyle bit 1
    end

    def os2_italic?
      return false unless @tables["OS/2"]

      u16(table_offset("OS/2") + 62).anybits?(0x0001) # fsSelection bit 0
    end

    def read_hhea
      offset = table_offset("hhea")
      @ascent = scale(i16(offset + 4))
      @descent = scale(i16(offset + 6))
      @num_hmetrics = u16(offset + 34)
      @cap_height = cap_height_from_os2 || @ascent
      @italic_angle = italic_angle_value
    end

    def cap_height_from_os2
      return nil unless @tables["OS/2"]

      offset = table_offset("OS/2")
      return nil if u16(offset) < 2 # sCapHeight only exists from version 2

      scale(i16(offset + 88))
    end

    def italic_angle_value
      from_post = @tables["post"] ? (i32(table_offset("post") + 4) / 65_536.0).round : 0
      return from_post unless from_post.zero?

      @italic ? DEFAULT_ITALIC_ANGLE : 0
    end

    # Locate a format-4 Unicode cmap subtable (preferring Windows 3,1) and
    # cache the offsets of its parallel segment arrays.
    def read_cmap
      base = table_offset("cmap")
      subtable = find_format4_subtable(base)
      raise Error, "TrueType font has no usable Unicode cmap" unless subtable

      @seg_count = u16(subtable + 6) / 2
      @cmap_end = subtable + 14
      @cmap_start = @cmap_end + (@seg_count * 2) + 2
      @cmap_delta = @cmap_start + (@seg_count * 2)
      @cmap_range = @cmap_delta + (@seg_count * 2)
    end

    def find_format4_subtable(base)
      fallback = nil
      u16(base + 2).times do |i|
        record = base + 4 + (i * 8)
        platform = u16(record)
        encoding = u16(record + 2)
        subtable = base + u32(record + 4)
        next unless u16(subtable) == 4

        return subtable if platform == 3 && encoding == 1

        fallback ||= subtable if platform.zero?
      end
      fallback
    end

    # cmap format 4 lookup: find the segment covering +code+ and map it to a
    # glyph index via idRangeOffset/idDelta.
    def glyph_for(code)
      segment = 0
      segment += 1 while segment < @seg_count && u16(@cmap_end + (2 * segment)) < code
      return 0 if segment >= @seg_count
      return 0 if u16(@cmap_start + (2 * segment)) > code

      range = u16(@cmap_range + (2 * segment))
      delta = i16(@cmap_delta + (2 * segment))
      return (code + delta) % 65_536 if range.zero?

      start = u16(@cmap_start + (2 * segment))
      glyph = u16(@cmap_range + (2 * segment) + range + (2 * (code - start)))
      glyph.zero? ? 0 : (glyph + delta) % 65_536
    end

    def read_postscript_name
      return "Embedded" unless @tables["name"]

      offset = table_offset("name")
      strings = offset + u16(offset + 4)
      u16(offset + 2).times do |i|
        record = offset + 6 + (i * 12)
        next unless u16(record + 6) == 6 # nameID 6 = PostScript name

        raw = @data[strings + u16(record + 10), u16(record + 8)] || ""
        # Keep printable ASCII, which also drops the 0x00s of UTF-16BE names.
        ascii = raw.bytes.grep(0x21..0x7E).pack("C*")
        return sanitize(ascii) unless ascii.empty?
      end
      "Embedded"
    end

    def sanitize(name)
      cleaned = name.gsub(/[^A-Za-z0-9-]/, "")
      cleaned.empty? ? "Embedded" : cleaned
    end

    def scale(value)
      (value * 1000.0 / @units_per_em).round
    end

    def u16(offset)
      (@data.getbyte(offset) << 8) | @data.getbyte(offset + 1)
    end

    def i16(offset)
      value = u16(offset)
      value >= 0x8000 ? value - 0x10000 : value
    end

    def u32(offset)
      (u16(offset) << 16) | u16(offset + 2)
    end

    def i32(offset)
      value = u32(offset)
      value >= 0x8000_0000 ? value - 0x1_0000_0000 : value
    end
  end
end
