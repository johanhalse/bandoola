module Bandoola
  # A JPEG image, embedded into a PDF as an image XObject. PDF can carry JPEG
  # data verbatim through the DCTDecode filter, so the file's bytes go into the
  # stream unchanged; only the pixel dimensions and color space need reading.
  #
  # A standalone value object that knows nothing about View or layout: it
  # supplies its intrinsic size to the layout pass and, at paint time,
  # registers itself with the page Resources and emits the `Do` that draws it.
  class Jpeg
    # SOF (Start Of Frame) markers carry the dimensions. SOF0..SOF15 are
    # 0xC0..0xCF, except DHT (C4), JPG (C8) and DAC (CC), which are not frames.
    NON_FRAME = [0xC4, 0xC8, 0xCC].freeze

    def self.load(src)
      new(File.binread(src))
    end

    def initialize(data)
      @data = data
      @width, @height, @components = read_frame(data)
    end

    attr_reader :width, :height

    # Pixel dimensions double as the intrinsic point size (72 DPI).
    def intrinsic_width
      width
    end

    def aspect
      width.to_f / height
    end

    # Append the operators that draw this image into +box+ ([left, top, width,
    # height]). PDF image space is the unit square, so the cm matrix scales it
    # to the box; no y flip is needed (unlike vector paths). Registers the
    # XObject by name.
    def paint_into(buffer, resources, box)
      left, top, width, height = box
      name = resources.add_image(self)
      bottom = top - height
      buffer << "q\n#{fmt(width)} 0 0 #{fmt(height)} #{fmt(left)} #{fmt(bottom)} cm\n" \
                "/#{name} Do\nQ\n"
    end

    # The image XObject body (dictionary + raw JPEG stream), as binary bytes.
    def xobject
      header = "<< /Type /XObject /Subtype /Image /Width #{width} /Height #{height} " \
               "/BitsPerComponent 8 /ColorSpace /#{color_space} /Filter /DCTDecode " \
               "/Length #{@data.bytesize} >>\nstream\n"
      header.b + @data + "\nendstream".b
    end

    private

    def color_space
      @components == 1 ? "DeviceGray" : "DeviceRGB"
    end

    # Walk the JPEG marker segments to the first frame header and read its
    # height, width and component count.
    def read_frame(data)
      offset = 2 # skip the SOI marker (FFD8)
      while offset < data.bytesize - 1
        unless data.getbyte(offset) == 0xFF
          offset += 1
          next
        end

        marker = data.getbyte(offset + 1)
        offset += 2
        next if standalone?(marker)

        length = (data.getbyte(offset) << 8) | data.getbyte(offset + 1)
        return frame_size(data, offset) if frame?(marker)

        offset += length
      end
      raise Error, "could not find JPEG frame header"
    end

    # Markers that carry no length segment: padding (FF), RSTn/SOI/EOI
    # (D0..D9) and TEM (01).
    def standalone?(marker)
      marker == 0xFF || marker.between?(0xD0, 0xD9) || marker == 0x01
    end

    def frame?(marker)
      marker.between?(0xC0, 0xCF) && !NON_FRAME.include?(marker)
    end

    # Inside a frame segment: [length:2][precision:1][height:2][width:2][comps:1]
    def frame_size(data, offset)
      height = (data.getbyte(offset + 3) << 8) | data.getbyte(offset + 4)
      width = (data.getbyte(offset + 5) << 8) | data.getbyte(offset + 6)
      components = data.getbyte(offset + 7)
      [width, height, components]
    end

    def fmt(value)
      format("%.2f", value).sub(/\.?0+\z/, "")
    end
  end
end
