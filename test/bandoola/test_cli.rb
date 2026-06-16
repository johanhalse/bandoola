require "test_helper"
require "tempfile"
require "stringio"

module Bandoola
  class TestCLI < Minitest::Test
    def with_file(body)
      Tempfile.create(["view", ".rb"]) do |file|
        file.write(body)
        file.flush
        yield file.path
      end
    end

    def test_renders_a_view_file_to_stdout
      out = StringIO.new
      code = with_file(<<~RUBY) { |path| Bandoola::CLI.run([path], out: out, err: StringIO.new) }
        class CliHello < Bandoola::View
          def view_template
            text { "Hello from the CLI" }
          end
        end
      RUBY

      assert_equal 0, code
      assert out.string.start_with?("%PDF-1.4")
      assert_includes out.string, "(Hello from the CLI) Tj"
    end

    def test_renders_the_last_view_when_a_file_defines_several
      out = StringIO.new
      with_file(<<~RUBY) { |path| Bandoola::CLI.run([path], out: out, err: StringIO.new) }
        class CliFirst < Bandoola::View
          def view_template = text { "first" }
        end
        class CliSecond < Bandoola::View
          def view_template = text { "second" }
        end
      RUBY

      assert_includes out.string, "(second) Tj"
      refute_includes out.string, "(first) Tj"
    end

    def test_missing_argument_is_an_error
      err = StringIO.new
      code = Bandoola::CLI.run([], out: StringIO.new, err: err)

      assert_equal 1, code
      assert_includes err.string, "usage"
    end

    def test_missing_file_is_an_error
      err = StringIO.new
      code = Bandoola::CLI.run(["does-not-exist.rb"], out: StringIO.new, err: err)

      assert_equal 1, code
      assert_includes err.string, "no such file"
    end

    def test_file_without_a_view_is_an_error
      err = StringIO.new
      code = with_file("_answer = 42\n") { |path| Bandoola::CLI.run([path], out: StringIO.new, err: err) }

      assert_equal 1, code
      assert_includes err.string, "no Bandoola::View"
    end
  end
end
