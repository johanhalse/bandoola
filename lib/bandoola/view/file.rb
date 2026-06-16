module Bandoola
  class View
    # Persisting a rendered document to disk.
    #
    # Mixed into View; #write reads the View instance's #contents. Named
    # Writer rather than File so it never shadows Ruby's ::File for code in a
    # View subclass body.
    module Writer
      # Write the most recently rendered contents to +path+. Returns self.
      def write(path)
        File.binwrite(path, contents)
        self
      end
    end
  end
end
