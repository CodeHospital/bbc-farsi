require "test_helper"

class PostMarkupTest < ActiveSupport::TestCase
  test "html: **bold** and __bold__ become <b>, and the rest is escaped" do
    assert_equal "<b>مالیات:</b> افزایش &lt;۵٪&gt; &amp; <b>بیشتر</b>",
                 PostMarkup.html("**مالیات:** افزایش <۵٪> & __بیشتر__")
  end

  test "html: a numbered list keeps its numbers with the bold label" do
    assert_equal "1. <b>تنش‌ها</b>: متن\n2. <b>مین‌ها</b>: متن",
                 PostMarkup.html("1. **تنش‌ها**: متن\n2. **مین‌ها**: متن")
  end

  test "html: heading lines become bold lines, without their markers" do
    assert_equal "<b>عنوان بخش</b>\nمتن", PostMarkup.html("## **عنوان بخش**\nمتن")
  end

  test "unpaired or cross-line markers are dropped instead of shown" do
    assert_equal "<b>کامل</b> و نیمه", PostMarkup.html("**کامل** و **نیمه")
    assert_equal "خط اول\nخط دوم", PostMarkup.plain("**خط اول\nخط دوم**")
  end

  test "leaves single asterisks, snake_case and plain text alone" do
    text = "قیمت ۲ * ۳ و some_variable_name"
    assert_equal text, PostMarkup.plain(text)
    assert_equal text, PostMarkup.asterisks(text)
  end

  test "asterisks: **bold** becomes WhatsApp/Bale *bold*" do
    assert_equal "*مالیات:* افزایش", PostMarkup.asterisks("**مالیات:** افزایش")
  end

  test "plain: removes the markers" do
    assert_equal "مالیات: افزایش\nبخش", PostMarkup.plain("**مالیات:** افزایش\n# بخش")
  end
end
