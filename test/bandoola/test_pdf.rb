require "test_helper"

module Bandoola
  class TestPDF < Minitest::Test
    def test_that_it_has_a_version_number
      assert ::Bandoola::VERSION
    end
  end
end
