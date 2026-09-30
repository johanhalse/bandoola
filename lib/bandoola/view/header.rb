module Bandoola
  class View
    # The PDF document structure that wraps the rendered page buffers: the file
    # header, the numbered objects (catalog, pages, one Page and content stream
    # per page, then the fonts and image XObjects used), the cross-reference
    # table of their byte offsets, and the trailer pointing at the root.
    #
    # The shared MediaBox and /Resources sit on the Pages node and are inherited
    # by every page, so they're declared once however many pages there are.
    #
    # Mixed into View; its methods run against the View instance, so they can
    # read @page_buffers, @resources and the geometry methods on the class.
    module Header
      private

      # Wrap @page_buffers in PDF structure and return the file as bytes. Built
      # in binary, since embedded fonts and images carry raw bytes.
      def serialize
        objects = build_objects

        out = String.new("%PDF-1.4\n", encoding: Encoding::ASCII_8BIT)
        # A binary comment marks the file as containing 8-bit data, which
        # keeps naive tools from mangling it as plain text.
        out << "%\xE2\xE3\xCF\xD3\n".b

        offsets = []
        objects.each_with_index do |body, index|
          offsets << out.bytesize
          # body.b keeps text bytes (which may be non-ASCII) and binary font/
          # image bytes alike from clashing with the buffer's encoding.
          out << "#{index + 1} 0 obj\n" << body.b << "\nendobj\n"
        end

        xref_offset = out.bytesize
        out << build_xref(offsets)
        out << build_trailer(objects.size, xref_offset)
        out
      end

      # The document's objects, in order: catalog (1), pages (2), the N Page
      # objects, the N content streams, then a block per used font, one
      # XObject per used image and one annotation per link. Object numbers are 1-based array positions.
      def build_objects
        pages = @page_buffers.size
        first_page = 3
        first_content = first_page + pages
        number = first_content + pages

        extras = []
        font_refs = {}
        @resources.fonts.each do |name, font|
          font_refs[name] = number
          extras.concat(font.pdf_objects(number))
          number += font.object_count
        end
        image_refs = {}
        @resources.images.each do |name, image|
          image_refs[name] = number
          extras << image.xobject
          number += 1
        end

        annot_refs = @page_links.map do |links|
          links.map do |rect, uri|
            extras << link_annotation(rect, uri)
            (number += 1) - 1
          end
        end

        page_objects = Array.new(pages) { |i| page_object(first_content + i, annot_refs[i]) }
        content_objects = @page_buffers.map { |buffer| content_object(buffer) }

        [catalog, pages_object(first_page, pages, font_refs, image_refs), *page_objects, *content_objects, *extras]
      end

      def catalog
        "<< /Type /Catalog /Pages 2 0 R >>"
      end

      # The Pages node holds the kid list and the inherited MediaBox/Resources.
      def pages_object(first_page, count, font_refs, image_refs)
        kids = (first_page...(first_page + count)).map { |n| "#{n} 0 R" }.join(" ")
        resources = "/Font << #{refs(font_refs)} >>"
        resources += " /XObject << #{refs(image_refs)} >>" unless image_refs.empty?
        "<< /Type /Pages /Kids [#{kids}] /Count #{count} " \
          "/MediaBox [0 0 #{width} #{height}] /Resources << #{resources} >> >>"
      end

      # A page lists its link annotations (by object number) in /Annots.
      def page_object(content_number, annot_numbers)
        annots = annot_numbers.empty? ? "" : " /Annots [#{annot_numbers.map { |n| "#{n} 0 R" }.join(" ")}]"
        "<< /Type /Page /Parent 2 0 R /Contents #{content_number} 0 R#{annots} >>"
      end

      # A clickable area ([left, bottom, right, top]) that opens +uri+. No
      # border, so it's invisible; the text's own styling marks it as a link.
      def link_annotation(rect, uri)
        corners = rect.map { |value| format("%.2f", value).sub(/\.?0+\z/, "") }.join(" ")
        escaped = uri.gsub(/[\\()]/) { |char| "\\#{char}" }
        "<< /Type /Annot /Subtype /Link /Rect [#{corners}] /Border [0 0 0] /A << /S /URI /URI (#{escaped}) >> >>"
      end

      def content_object(buffer)
        "<< /Length #{buffer.bytesize} >>\nstream\n#{buffer}\nendstream"
      end

      def refs(name_to_number)
        name_to_number.map { |name, number| "/#{name} #{number} 0 R" }.join(" ")
      end

      def build_xref(offsets)
        # The table opens with a free entry for object 0, then one
        # fixed-width line per object giving its byte offset.
        rows = +"0000000000 65535 f \n"
        offsets.each do |offset|
          rows << format("%010d 00000 n \n", offset)
        end
        "xref\n0 #{offsets.size + 1}\n#{rows}"
      end

      def build_trailer(object_count, xref_offset)
        "trailer\n<< /Size #{object_count + 1} /Root 1 0 R >>\n" \
          "startxref\n#{xref_offset}\n%%EOF\n"
      end
    end
  end
end
