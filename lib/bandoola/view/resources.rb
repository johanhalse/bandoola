module Bandoola
  class View
    # Collects the fonts and image XObjects referenced by the content stream
    # during the paint pass, so the serializer can emit them as objects and
    # list them in the page's /Resources. Each gets a name used by the content
    # stream: F1, F2, … for fonts (the Tf operator) and Im1, Im2, … for images
    # (the Do operator).
    #
    # Fonts are resolved lazily through +font_resolver+ (a callable name ->
    # Font), so a font registered but never used costs nothing.
    class Resources
      def initialize(font_resolver)
        @font_resolver = font_resolver
        @fonts = {}  # face key => [resource_name, font]
        @images = {} # image => [resource_name, image]
        @links = []  # [rect, uri] on the page being painted
      end

      # The used fonts/images as [resource_name, …] pairs, in first-use order.
      def fonts
        @fonts.values
      end

      def images
        @images.values
      end

      # Resolve a (family, weight) to a face and return [resource_name,
      # native_weight, font]. Faces are deduped by the resolver's cache key, so
      # two weights of one family share a resource only if they map to one file.
      def font(family, weight)
        key, font, native = @font_resolver.call(family, weight)
        entry = (@fonts[key] ||= ["F#{@fonts.size + 1}", font])
        [entry[0], native, font]
      end

      # Record a link area ([left, bottom, right, top]) on the current page.
      def add_link(rect, uri)
        @links << [rect, uri]
      end

      # The links recorded since the last call, i.e. those of the page just
      # painted, leaving the list empty for the next page.
      def take_links
        links = @links
        @links = []
        links
      end

      # Resource name for an image, deduped so the same image painted more than
      # once (e.g. a logo in a header repeated on every page) embeds once.
      def add_image(image)
        entry = (@images[image] ||= ["Im#{@images.size + 1}", image])
        entry[0]
      end
    end
  end
end
