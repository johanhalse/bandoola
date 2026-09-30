require "test_helper"

module Bandoola
  class TestFonts < Minitest::Test
    Style = Bandoola::View::Style
    TTF = File.expand_path("../fixtures/roboto.ttf", __dir__)
    ITALIC_TTF = File.expand_path("../fixtures/roboto-italic.ttf", __dir__)

    def test_font_class_records_the_name
      assert_equal "sans", Style.parse("font-sans").font
      assert_equal "serif", Style.parse("font-serif").font
      assert_equal "cool", Style.parse("font-cool").font
      assert_nil Style.parse("").font
    end

    def test_weight_classes_are_parsed_as_weights_not_families
      assert_equal 100, Style.parse("font-thin").font_weight
      assert_equal 200, Style.parse("font-extralight").font_weight
      assert_equal 300, Style.parse("font-light").font_weight
      assert_equal 400, Style.parse("font-normal").font_weight
      assert_equal 500, Style.parse("font-medium").font_weight
      assert_equal 600, Style.parse("font-semibold").font_weight
      assert_equal 700, Style.parse("font-bold").font_weight
      assert_equal 800, Style.parse("font-extrabold").font_weight
      assert_equal 900, Style.parse("font-black").font_weight
      assert_nil Style.parse("font-thin").font
      assert_nil Style.parse("font-black").font
      assert_nil Style.parse("font-bold").font # a weight is not a family
      assert_nil Style.parse("font-sans").font_weight
    end

    def test_text_size_classes
      assert_equal 12, Style.parse("text-xs").text_size
      assert_equal 16, Style.parse("text-base").text_size
      assert_equal 20, Style.parse("text-xl").text_size
      assert_equal 24, Style.parse("text-2xl").text_size
      assert_equal 128, Style.parse("text-9xl").text_size
      assert_nil Style.parse("").text_size
    end

    def test_text_size_and_text_color_share_the_prefix_without_clashing
      style = Style.parse("text-cyan-500 text-3xl")

      assert_equal 30, style.text_size
      refute_nil style.text_color # the size token did not wipe out the color
    end

    class SizedView < Bandoola::View
      def view_template
        text(class: "text-sm") { "small" }
        text { "default" }
        text(class: "text-4xl") { "big" }
      end
    end

    def test_text_size_drives_the_tf_operator
      view = SizedView.new
      view.render
      sizes = view.contents.scan(%r{/F\d+ (\d+) Tf}).flatten.map(&:to_i)

      assert_includes sizes, 14  # text-sm
      assert_includes sizes, 24  # default
      assert_includes sizes, 36  # text-4xl
    end

    class StandardWeightView < Bandoola::View
      def view_template
        text(class: "font-normal") { "normal" }
        text(class: "font-medium") { "medium" }
        text(class: "font-bold") { "bold" }
      end
    end

    def test_standard_font_bold_uses_the_real_bold_base_font
      view = StandardWeightView.new
      view.render

      # bold -> a real Helvetica-Bold face (no synthetic stroke); intermediate
      # weights with no standard face (medium) are faux-bold.
      assert_includes view.contents, "/BaseFont /Helvetica-Bold"
      assert_includes view.contents, "/BaseFont /Helvetica /Encoding" # the regular face too
      assert_equal 1, view.contents.scan(/[\d.]+ w\n2 Tr/).length # only medium is faux
    end

    class EmbeddedWeightView < Bandoola::View
      register_font :roboto, TTF # regular only

      def view_template
        text(class: "font-roboto font-bold") { "embedded bold" }
      end
    end

    def test_embedded_font_without_a_bold_file_is_faux_bold
      view = EmbeddedWeightView.new
      view.render

      assert_includes view.contents, "2 Tr" # synthesised, since the .ttf is regular-only
    end

    class TwoFileFontView < Bandoola::View
      # Two files registered (here the same fixture stands in for both).
      register_font :duo, regular: TTF, bold: TTF

      def view_template
        text(class: "font-duo font-bold") { "real embedded bold" }
      end
    end

    def test_registering_a_bold_file_avoids_faux_bold
      view = TwoFileFontView.new
      view.render

      assert_includes view.contents, "/Subtype /Type0"
      refute_includes view.contents, "2 Tr" # the bold face matches the weight exactly
    end

    class HeavyStandardView < Bandoola::View
      def view_template
        text(class: "font-black") { "black" }
      end
    end

    def test_weights_above_bold_use_the_bold_face_plus_faux_bold
      view = HeavyStandardView.new
      view.render

      assert_includes view.contents, "/BaseFont /Helvetica-Bold"
      assert_match(/[\d.]+ w\n2 Tr/, view.contents) # the extra 200 beyond bold is synthesised
    end

    class LightStandardView < Bandoola::View
      def view_template
        text(class: "font-thin") { "thin" }
        text(class: "font-light") { "light" }
      end
    end

    def test_weights_below_normal_use_the_regular_face_without_faux_bold
      view = LightStandardView.new
      view.render

      refute_includes view.contents, "Helvetica-Bold"
      refute_includes view.contents, "2 Tr"
    end

    class ThinFaceView < Bandoola::View
      register_font :pair, thin: ITALIC_TTF, regular: TTF

      def view_template
        text(class: "font-pair font-thin") { "thin" }
      end
    end

    def test_registered_thin_face_is_used_for_font_thin
      view = ThinFaceView.new
      view.render

      assert_includes view.contents, "/BaseFont /Roboto-Italic"
      refute_includes view.contents, "2 Tr"
    end

    class BoldDivView < Bandoola::View
      def view_template
        div(class: "font-bold") { text { "inherits bold" } }
      end
    end

    def test_weight_inherits_from_an_ancestor_div
      view = BoldDivView.new
      view.render

      # The inherited bold reaches the text: a standard family resolves to its
      # real bold base font.
      assert_includes view.contents, "/BaseFont /Helvetica-Bold"
    end

    class StandardFontsView < Bandoola::View
      def view_template
        text(class: "font-serif") { "serif" }
        text(class: "font-mono") { "mono" }
        text { "default sans" }
      end
    end

    def test_builtin_fonts_map_to_standard_base_fonts
      view = StandardFontsView.new
      view.render

      assert_includes view.contents, "/BaseFont /Times-Roman"
      assert_includes view.contents, "/BaseFont /Courier"
      assert_includes view.contents, "/BaseFont /Helvetica"
    end

    class EmbeddedView < Bandoola::View
      register_font :cool, TTF

      def view_template
        text(class: "font-cool") { "Lorem ipsum" }
      end
    end

    def test_registered_font_is_embedded
      view = EmbeddedView.new
      view.render

      assert_includes view.contents, "/Subtype /Type0"
      assert_includes view.contents, "/FontFile2"
      assert_includes view.contents, "/FontDescriptor"
      assert_includes view.contents, "/W ["
      # The raw TrueType program (sfnt version 0x00010000) is embedded.
      assert_includes view.contents, "\x00\x01\x00\x00".b
    end

    class InheritedFontView < Bandoola::View
      register_font :cool, TTF

      def view_template
        div(class: "font-cool") do
          text { "inherits cool" }
        end
      end
    end

    def test_text_inherits_font_from_an_ancestor_div
      inherited = InheritedFontView.new
      inherited.render
      direct = EmbeddedView.new
      direct.render

      # Both reference the embedded (Type0) font for their text, shown as glyph
      # ids; the inherited text reaches the embedded font just like the direct.
      assert_includes inherited.contents, "/Subtype /Type0"
      assert_match(/<[0-9A-F]+> Tj/, inherited.contents)
      assert_match(/<[0-9A-F]+> Tj/, direct.contents)
    end

    def test_unknown_font_raises
      klass = Class.new(Bandoola::View) do
        def view_template = text(class: "font-missing") { "x" }
      end

      assert_raises(Bandoola::Error) { klass.new.render }
    end

    class StandardSwedishView < Bandoola::View
      def view_template
        text { "Åäö" } # standard (sans) font
      end
    end

    def test_standard_font_text_is_encoded_as_winansi
      view = StandardSwedishView.new
      view.render
      bytes = view.contents

      # Åäö becomes the single-byte WinAnsi codes C5 E4 F6, not UTF-8 C3 85 ...
      assert_includes bytes, "(\xC5\xE4\xF6)".b
      refute_includes bytes, "\xC3\x85".b # no stray UTF-8 lead byte
    end

    class UnicodeView < Bandoola::View
      register_font :roboto, TTF

      def view_template
        text(class: "font-roboto") { "Räk Привет Ελληνικά" }
      end
    end

    def test_embedded_font_renders_any_unicode_via_identity_h
      view = UnicodeView.new
      view.render

      # Composite font with Identity-H: text is glyph ids, with a ToUnicode map.
      assert_includes view.contents, "/Subtype /Type0"
      assert_includes view.contents, "/Encoding /Identity-H"
      assert_includes view.contents, "/ToUnicode"
      # The shown text is a hex string of 2-byte glyph ids, not a literal.
      assert_match(/<[0-9A-F]+> Tj/, view.contents)
    end

    class MultiFontView < Bandoola::View
      register_font :roboto, TTF
      register_font :gowun, File.expand_path("../fixtures/gowun.ttf", __dir__)

      def view_template
        text(class: "font-roboto") { "Привет" }  # Roboto covers Cyrillic
        text(class: "font-gowun") { "안녕" }       # Gowun covers Hangul
      end
    end

    def test_two_embedded_fonts_coexist_in_one_document
      view = MultiFontView.new
      view.render

      # Two distinct embedded font programs, two resources, both shown as glyph ids.
      assert_equal 2, view.contents.scan("/FontFile2").length
      assert_match(%r{/Font << /F1 \d+ 0 R /F2 \d+ 0 R >>}, view.contents)
      assert_includes view.contents, "/BaseFont /Roboto-Regular"
      assert_includes view.contents, "/BaseFont /GowunDodum-Regular"
    end

    class ItalicView < Bandoola::View
      register_font :"roboto-italic", ITALIC_TTF

      def view_template
        text(class: "font-roboto-italic") { "Räk Привет (italic)" }
      end
    end

    def test_italic_font_embeds_with_an_italic_descriptor
      view = ItalicView.new
      view.render

      assert_includes view.contents, "/FontFile2"          # the italic program is embedded
      assert_match(%r{/ItalicAngle -?\d+}, view.contents)  # a non-zero slant
      refute_includes view.contents, "/ItalicAngle 0"
      # Flags carry the italic bit (64) on top of nonsymbolic (32).
      assert_match(%r{/Flags 96\b}, view.contents)
    end

    def test_true_type_font_detects_italic_from_macstyle
      regular = Bandoola::TrueTypeFont.load(TTF)
      italic = Bandoola::TrueTypeFont.load(ITALIC_TTF)

      assert_equal 0, regular.italic_angle
      assert_operator italic.italic_angle, :<, 0 # leans right
    end

    def test_embedded_font_has_glyphs_for_accented_and_cyrillic
      ttf = Bandoola::TrueTypeFont.load(TTF)

      # å ä ö Å Ä Ö é ü, plus Cyrillic П и and Greek α (Roboto covers these).
      [0xE5, 0xE4, 0xF6, 0xC5, 0xC4, 0xD6, 0xE9, 0xFC, 0x041F, 0x0438, 0x03B1].each do |codepoint|
        assert_operator ttf.glyph(codepoint), :>, 0, format("missing glyph U+%04X", codepoint)
      end
    end

    def test_standard_font_characters_outside_windows_1252_become_placeholders
      klass = Class.new(Bandoola::View) do
        # CJK is outside CP1252, and the standard fonts can't embed glyphs for it
        def view_template = text { "A 你好" }
      end
      contents = klass.new.render

      assert_includes contents, "(A ??) Tj" # unsupported chars replaced with ?
    end

    def test_true_type_font_reads_metrics
      ttf = Bandoola::TrueTypeFont.load(TTF)

      assert_operator ttf.ascent, :>, 0
      assert_operator ttf.descent, :<, 0
      widths = ttf.widths(65, 90) # 'A'..'Z'
      assert_equal 26, widths.length
      assert(widths.all? { |advance| advance.is_a?(Integer) && advance.positive? })
    end
  end
end
