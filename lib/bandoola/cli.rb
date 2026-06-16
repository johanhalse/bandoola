module Bandoola
  # The `bandoola` command-line tool. It loads a Ruby file that defines a
  # Bandoola::View subclass, renders it, and writes the PDF bytes to an IO
  # (stdout by default), so a document can be produced with:
  #
  #   bundle exec bandoola foo.rb > foo.pdf
  #
  # If the file defines more than one view, the last one defined is rendered.
  class CLI
    # Raised for problems the user can fix (bad arguments, missing file, no
    # view); reported as a tidy message rather than a backtrace.
    class Error < Bandoola::Error
    end

    # Run the tool. Returns a process exit status (0 on success, 1 on a
    # user-facing error). +out+ receives the PDF; +err+ receives messages.
    def self.run(argv, out: $stdout, err: $stderr)
      path = argv.first
      raise Error, "usage: bandoola FILE.rb" if path.nil? || path.empty?
      raise Error, "no such file: #{path}" unless File.file?(path)

      view_class = load_view(path)
      out.binmode if out.respond_to?(:binmode)
      out.write(view_class.new.render)
      0
    rescue Error => e
      err.puts "bandoola: #{e.message}"
      1
    end

    # Load +path+ and return the View subclass it defined. Comparing the
    # registry before and after isolates the file's own view(s) from any
    # others already loaded.
    def self.load_view(path)
      known = View.registry.dup
      load File.expand_path(path)
      defined_views = View.registry - known
      raise Error, "#{path} defines no Bandoola::View subclass" if defined_views.empty?

      defined_views.last
    end
    private_class_method :load_view
  end
end
