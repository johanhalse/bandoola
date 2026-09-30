module Bandoola
  class View
    # A piece of inline text. Spans never lay themselves out; the InlineRun
    # holding them breaks their words into lines and asks each span to measure
    # and draw its share. A span's own font-*/weight classes win over the
    # inherited ones, like Text; text-<size> and text-<color> apply per span.
    # Padding, margin and alignment classes are ignored on spans.
    class Span < Text
      def family_for(font) = style.font || font
      def weight_for(weight) = style.font_weight || weight
      def size = font_size
      # This span's line height under the inherited +typeset+ leading.
      def leading(typeset) = line_height_for(typeset.leading)

      # Width of +string+ in this span's face; 0 without a measurer.
      def width_of(string, typeset)
        return 0.0 unless typeset.measure

        typeset.measure.call(string, family_for(typeset.font), weight_for(typeset.weight), size)
      end

      # Draw +string+ with its baseline starting at +origin+ ([x, y]), in the
      # face resolved from the inherited [font, weight].
      def paint_piece(buffer, resources, string, origin, inherited)
        font, weight = inherited
        name, native, face = resources.font(family_for(font), weight_for(weight))
        setup = text_state(weight_for(weight) - native)

        width = face.width_of(string, size)

        buffer << "q\n#{setup}" if setup
        buffer << show(name, face, string, *origin)
        buffer << "Q\n" if setup
        buffer << underline(*origin, width)
        annotate(resources, origin, width)
      end

      private

      # A hook for spans that attach something to the page where they're drawn.
      def annotate(_resources, _origin, _width); end
    end

    # The a element: a span that is also a link. Each piece it draws gets a
    # clickable area on its page pointing at +href+ (a URI).
    class A < Span
      # How far the clickable area reaches below the baseline and above it, as
      # fractions of the font size — roughly the glyphs' descent and ascent.
      DESCENT = 0.25
      ASCENT = 0.9

      attr_reader :href

      def initialize(style, content, href)
        super(style, content)
        @href = href
      end

      private

      def annotate(resources, origin, width)
        left, baseline = origin
        rect = [left, baseline - (size * DESCENT), left + width, baseline + (size * ASCENT)]
        resources.add_link(rect, href)
      end
    end

    # An anonymous block that holds consecutive spans and lays them out as one
    # paragraph: a greedy word wrap across span boundaries, where each line is
    # as tall as its tallest span and every span on it shares a baseline. Words
    # break only at whitespace, so "cool" + "er" in two spans stays together.
    class InlineRun < Element
      def initialize
        super(Style.none)
      end

      def content_height(_left, _top, avail, _avail_height, typeset)
        @lines = LineBreaker.new(children, avail, typeset).lines
        @lines.sum(&:height)
      end

      def paint(buffer, resources, font = "sans", weight = NORMAL_WEIGHT)
        line_top = top
        (@lines || []).each do |line|
          baseline = line_top - line.ascent
          line.pieces.each do |span, text, offset|
            span.paint_piece(buffer, resources, text, [x + offset, baseline], [font, weight])
          end
          line_top -= line.height
        end
      end

      # The spans have no geometry of their own; only the run moves.
      def offset(delta)
        @top += delta
      end
    end

    # Breaks a run of spans into lines no wider than +avail+.
    class LineBreaker
      # +pieces+ are [span, text, x offset]; +ascent+ is the distance from the
      # line's top to its shared baseline.
      Line = Struct.new(:pieces, :width, :height, :ascent)

      TOKEN = /\n|[^\S\n]+|\S+/

      attr_reader :lines

      def initialize(spans, avail, typeset)
        @spans = spans
        @avail = avail
        @typeset = typeset
        @lines = []
        @line = new_line
        @space = nil # [span, width] of the gap before the next word
        chunks.each { |parts| consume(parts) }
        finish(@spans.last) if @line.pieces.any? || @lines.empty?
      end

      private

      # The spans' content as chunks: a hard break, a space, or a word — the
      # [span, text] parts of adjacent non-space tokens, joined across spans.
      def chunks
        tokens = @spans.flat_map { |span| span.content.scan(TOKEN).map { |text| [span, text] } }
        tokens.chunk_while { |(_, left), (_, right)| word?(left) && word?(right) }
      end

      def word?(text) = !text.match?(/\s/)

      def consume(parts)
        span, text = parts.first
        if text == "\n"
          finish(span)
        elsif !word?(text)
          @space = [span, span.width_of(" ", @typeset)] if @line.pieces.any?
        else
          place(parts)
        end
      end

      # Add a word after the pending space, or start a new line when it would
      # overflow this one.
      def place(parts)
        widths = parts.map { |span, text| span.width_of(text, @typeset) }
        finish(parts.first[0]) if @line.pieces.any? && @line.width + gap + widths.sum > @avail + Element::EPSILON

        cursor = @line.width + gap
        parts.each_with_index do |(span, text), index|
          if index.zero? && continues?(span)
            @line.pieces.last[1] << " " << text # one run of the same span: draw it in a single Tj
          else
            @line.pieces << [span, +text, cursor]
          end
          cursor += widths[index]
        end
        @line.width = cursor
        @space = nil
      end

      def gap = @space ? @space[1] : 0.0

      # Whether +span+'s word joins the previous piece across a space in the same span.
      def continues?(span)
        last = @line.pieces.last
        @space && last && last[0] == span && @space[0] == span
      end

      def new_line = Line.new([], 0.0, 0.0, 0.0)

      # Close the current line and start a fresh one. Each span (or +fallback+
      # when the line is empty) needs its font size plus half its extra leading
      # above the baseline and the other half below; the line is tall enough
      # for the most demanding span on each side, as in CSS.
      def finish(fallback)
        spans = @line.pieces.map(&:first)
        spans = [fallback] if spans.empty?
        halves = spans.map { |span| (span.leading(@typeset) - span.size) / 2.0 }
        above = spans.zip(halves).map { |span, half| span.size + half }.max
        @line.ascent = above
        @line.height = above + halves.max
        @lines << @line
        @line = new_line
        @space = nil
      end
    end
  end
end
