module Bandoola
  # One of the 14 standard PDF fonts (no embedding needed): viewers ship the
  # metrics, so a single Font object naming the BaseFont is enough. Text is
  # single-byte WinAnsiEncoding, which covers Latin/Western European only.
  class StandardFont
    def initialize(base_font)
      @base_font = base_font
    end

    # How many PDF objects this font occupies (for object numbering).
    def object_count
      1
    end

    # The PDF object bodies, given the object number of the first.
    def pdf_objects(_first)
      ["<< /Type /Font /Subtype /Type1 /BaseFont /#{@base_font} /Encoding /WinAnsiEncoding >>"]
    end

    # Encode a string as a PDF literal for the Tj operator. Transcode UTF-8 to
    # Windows-1252 (characters outside it become "?") and escape delimiters.
    def encode(string)
      bytes = string.encode("Windows-1252", invalid: :replace, undef: :replace, replace: "?").b
      "(#{bytes.gsub(/[\\()]/) { |char| "\\#{char}" }})"
    end

    COURIER_WIDTH = 600 # Courier is monospaced
    QUESTION_MARK = 0x3F # fallback for characters outside the metric table

    # The width of +string+ at +size+ points, from the Adobe Core metrics.
    def width_of(string, size)
      string.codepoints.sum { |codepoint| char_width(codepoint) } * size / 1000.0
    end

    private

    def char_width(codepoint)
      return COURIER_WIDTH if @base_font.start_with?("Courier")

      table = METRICS.fetch(@base_font)
      table[codepoint] || table[QUESTION_MARK]
    end
  end

  # A TrueType font embedded as a Type0 (composite) font with Identity-H
  # encoding. Text is written as the font's own 2-byte glyph ids, which lifts
  # the 256-character limit of simple fonts: any Unicode the font has a glyph
  # for — accented Latin, Cyrillic, CJK — renders. It collects the glyphs used
  # during painting so the /W widths and the /ToUnicode map cover exactly them.
  #
  # It occupies five objects: the Type0 font, the CIDFont descendant, the
  # FontDescriptor, the FontFile2 program, and the ToUnicode CMap.
  class EmbeddedFont
    DEFAULT_WIDTH = 1000

    CMAP_HEADER = <<~CMAP.freeze
      /CIDInit /ProcSet findresource begin
      12 dict begin
      begincmap
      /CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def
      /CMapName /Adobe-Identity-UCS def
      /CMapType 2 def
      1 begincodespacerange
      <0000> <FFFF>
      endcodespacerange
    CMAP

    CMAP_FOOTER = <<~CMAP.freeze
      endcmap
      CMapName currentdict /CMap defineresource pop
      end
      end
    CMAP

    def self.load(path, compact: true)
      new(TrueTypeFont.load(path), compact: compact)
    end

    def initialize(ttf, compact: true)
      @ttf = ttf
      @compact = compact
      @codes = {}    # content-stream code => Unicode code point
      @order = [0]   # compact mode: code => original glyph id (0 = .notdef)
      @ids = { 0 => 0 } # compact mode: original glyph id => code
    end

    def object_count
      5
    end

    # The width of +string+ at +size+ points, summing the glyphs' advances.
    def width_of(string, size)
      string.codepoints.sum { |codepoint| @ttf.width(codepoint) } * size / 1000.0
    end

    # Encode a string as Identity-H: each character becomes a 2-byte code,
    # written as a PDF hex string for the Tj operator. In compact mode the code
    # is a freshly assigned dense id; otherwise it's the original glyph id.
    # Records the codes used so /W and /ToUnicode can describe them.
    def encode(string)
      hex = string.each_char.map do |char|
        codepoint = char.ord
        code = code_for(@ttf.glyph(codepoint))
        @codes[code] = codepoint
        format("%04X", code)
      end
      "<#{hex.join}>"
    end

    def code_for(glyph)
      return glyph unless @compact

      @ids[glyph] ||= begin
        @order << glyph
        @order.size - 1
      end
    end

    def pdf_objects(first)
      descendant = first + 1
      descriptor = first + 2
      file = first + 3
      unicode = first + 4
      [type0_font(descendant, unicode), cid_font(descriptor), font_descriptor(file),
       font_file, to_unicode]
    end

    private

    def name
      @ttf.postscript_name
    end

    def type0_font(descendant, unicode)
      "<< /Type /Font /Subtype /Type0 /BaseFont /#{name} /Encoding /Identity-H " \
        "/DescendantFonts [#{descendant} 0 R] /ToUnicode #{unicode} 0 R >>"
    end

    def cid_font(descriptor)
      "<< /Type /Font /Subtype /CIDFontType2 /BaseFont /#{name} " \
        "/CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> " \
        "/FontDescriptor #{descriptor} 0 R /CIDToGIDMap /Identity " \
        "/DW #{DEFAULT_WIDTH} /W [#{widths}] >>"
    end

    # One "code [width]" entry per used code (CID equals the content-stream
    # code under the Identity map). In compact mode the code maps back to the
    # original glyph through @order.
    def widths
      @codes.keys.sort.map { |code| "#{code} [#{@ttf.glyph_width(original(code))}]" }.join(" ")
    end

    # The original glyph id behind a content-stream code.
    def original(code)
      @compact ? @order[code] : code
    end

    def font_descriptor(file)
      bbox = @ttf.font_bbox.join(" ")
      "<< /Type /FontDescriptor /FontName /#{name} /Flags #{@ttf.flags} " \
        "/FontBBox [#{bbox}] /ItalicAngle #{@ttf.italic_angle} /Ascent #{@ttf.ascent} " \
        "/Descent #{@ttf.descent} /CapHeight #{@ttf.cap_height} /StemV 80 " \
        "/FontFile2 #{file} 0 R >>"
    end

    # The embedded font program: a subset built from exactly the glyphs used,
    # so the file ships a few KB instead of the whole font. Compact mode also
    # renumbers glyphs (shrinking loca/hmtx); sparse mode keeps glyph ids.
    # Falls back to full embedding if the font can't be subset (e.g. CFF).
    # Length1 is the size of the (uncompressed) TrueType data — equal to Length
    # since no filter is applied.
    def font_file
      bytes = subset
      "<< /Length #{bytes.bytesize} /Length1 #{bytes.bytesize} >>\nstream\n".b + bytes + "\nendstream".b
    end

    def subset
      if @compact
        TrueTypeSubset.compact(@ttf.data, @order)
      else
        TrueTypeSubset.sparse(@ttf.data, @codes.keys)
      end
    rescue StandardError
      @ttf.data
    end

    # The ToUnicode CMap maps content-stream codes back to Unicode so the text
    # stays searchable and copyable.
    def to_unicode
      body = +CMAP_HEADER
      entries = @codes.map { |code, codepoint| "<#{format("%04X", code)}> <#{utf16(codepoint)}>" }
      entries.each_slice(100) do |chunk|
        body << "#{chunk.size} beginbfchar\n#{chunk.join("\n")}\nendbfchar\n"
      end
      body << CMAP_FOOTER
      "<< /Length #{body.bytesize} >>\nstream\n#{body}endstream"
    end

    # A code point as UTF-16BE hex (a surrogate pair for non-BMP code points).
    def utf16(codepoint)
      [codepoint].pack("U").encode("UTF-16BE").unpack1("H*").upcase
    end
  end
end
