require "test_helper"
require "minitest/mock"

class ApiControllerTest < ActionDispatch::IntegrationTest
  TOKEN = "test-token"

  def run
    Rails.application.credentials.stub(:dig, TOKEN) { super }
  end

  test "トークンがないと 401" do
    get api_path
    assert_response :unauthorized

    get api_path, params: { token: "wrong" }
    assert_response :unauthorized
  end

  test "ガイドはテキストで返る" do
    get api_path, params: { token: TOKEN }
    assert_response :success
    assert_equal "text/plain", response.media_type
    assert_includes response.body, "token=#{TOKEN}"
  end

  test "Bearer でも認証できる" do
    get api_path, headers: { "Authorization" => "Bearer #{TOKEN}" }
    assert_response :success
  end

  test "期間の記録を CSV で返す" do
    get api_timelog_path(format: :csv), params: { token: TOKEN, from: "2025-03-18", to: "2025-03-18" }
    assert_response :success
    assert_equal "text/plain", response.media_type
    assert_equal "date,start_time,end_time,minutes,what,category,kind", response.body.lines.first.chomp
    assert_equal 3, response.body.lines.size
  end

  test "期間外は含まない" do
    get api_timelog_path(format: :csv), params: { token: TOKEN, from: "2026-01-01", to: "2026-01-31" }
    assert_equal 1, response.body.lines.size
  end

  test "SQL で集計できる" do
    get api_query_path(format: :csv), params: { token: TOKEN, sql: "SELECT count(*) AS n FROM timelog" }
    assert_response :success
    assert_equal "n\n2\n", response.body
  end

  test "許可していないテーブルは読めない" do
    get api_query_path(format: :csv), params: { token: TOKEN, sql: "SELECT email_address FROM users" }
    assert_response :bad_request
  end

  test "書き込みはできない" do
    get api_query_path(format: :csv), params: { token: TOKEN, sql: "DELETE FROM records" }
    assert_response :bad_request
    assert_equal 2, Record.count
  end

  test "上限を超えると打ち切る" do
    sql = "WITH a(n) AS (VALUES (1),(2),(3),(4),(5),(6),(7),(8),(9),(10)) SELECT 1 FROM a, a b, a c, a d"
    get api_query_path(format: :csv), params: { token: TOKEN, sql: sql }
    assert_equal ReadonlyQuery::MAX_ROWS + 2, response.body.lines.size
    assert_equal "# truncated at #{ReadonlyQuery::MAX_ROWS} rows", response.body.lines.last.chomp
  end
end
