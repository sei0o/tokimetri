require "test_helper"

class RecordTest < ActiveSupport::TestCase
  setup do
    @page = Page.create!(date: Date.new(2026, 11, 27))
    @page.records.create!(what: "昼食", category: "生活")
  end

  test "括弧の中は見ずにカテゴリを推測する" do
    assert_equal "生活", Record.guess_category("昼食（やよい軒）")
  end

  test "カテゴリが空のまま保存すると推測で埋める" do
    record = @page.records.create!(what: "昼食（もりかわ）")
    assert_equal "生活", record.category
  end
end
