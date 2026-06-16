require_relative "bandoola/version"

module Bandoola
  class Error < StandardError; end
end

require_relative "bandoola/svg"
require_relative "bandoola/jpeg"
require_relative "bandoola/true_type_font"
require_relative "bandoola/true_type_subset"
require_relative "bandoola/font"
require_relative "bandoola/standard_metrics"
require_relative "bandoola/view"
require_relative "bandoola/cli"
