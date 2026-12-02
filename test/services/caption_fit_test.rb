require "test_helper"

class CaptionFitTest < ActiveSupport::TestCase
  test "returns the body untouched when it fits" do
    assert_equal "one\n\ntwo", CaptionFit.body("one\n\ntwo", 100)
  end

  test "drops whole trailing paragraphs first" do
    assert_equal "aaaa\n\nbbbb", CaptionFit.body("aaaa\n\nbbbb\n\ncccc\n\ndddd", 12)
  end

  test "cuts the first paragraph when it alone is too long" do
    result = CaptionFit.body("x" * 100, 20)
    assert_operator result.length, :<=, 20
    assert result.end_with?("...")
  end

  test "measures with the given block so escaped entities are never split" do
    escaped = ->(text) { CGI.escapeHTML(text).length }
    result = CaptionFit.body("&" * 100, 30, &escaped)
    assert_operator escaped.call(result), :<=, 30
  end

  test "an empty budget gives an empty body" do
    assert_equal "", CaptionFit.body("text", 0)
    assert_equal "", CaptionFit.body("text", -5)
  end
end
