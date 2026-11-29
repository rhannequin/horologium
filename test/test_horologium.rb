# frozen_string_literal: true

require "test_helper"
require "yaml"

class TestHorologium < Minitest::Test
  def test_that_it_has_a_version_number
    refute_nil ::Horologium::VERSION
  end

  def test_citation_cites_the_current_version
    citation = YAML.safe_load_file(
      File.expand_path("../CITATION.cff", __dir__),
      permitted_classes: [Date]
    )

    assert_equal ::Horologium::VERSION, citation["version"]
  end
end
