require "csv"

class ReadonlyQuery
  TABLES = %w[timelog records pages planner_lists planner_items].freeze
  MAX_ROWS = 1000

  TIMELOG = <<~SQL.freeze
    CREATE TEMP VIEW timelog AS
    SELECT p.date,
           strftime('%Y-%m-%d %H:%M', r.start_time) AS start_time,
           strftime('%Y-%m-%d %H:%M', r.end_time) AS end_time,
           CAST(round((julianday(r.end_time) - julianday(r.start_time)) * 1440) AS INTEGER) AS minutes,
           r.what, r.category, r.kind
    FROM records r JOIN pages p ON p.id = r.page_id
    ORDER BY p.date, r.start_time, r.id
  SQL

  READ, SELECT, FUNCTION = 20, 21, 31

  Result = Data.define(:columns, :rows, :truncated) do
    def to_csv
      csv = CSV.generate do |out|
        out << columns
        rows.each { out << _1 }
      end
      truncated ? csv + "# truncated at #{MAX_ROWS} rows\n" : csv
    end

    def to_hashes = rows.map { columns.zip(_1).to_h }
  end

  def self.run(sql, *binds)
    db = SQLite3::Database.new(ActiveRecord::Base.connection_db_config.database, readonly: true)
    db.execute(TIMELOG)
    db.authorizer = method(:authorize)

    stmt = db.prepare(sql)
    stmt.bind_params(*binds)
    rows = stmt.first(MAX_ROWS + 1)
    Result.new(columns: stmt.columns, rows: rows.first(MAX_ROWS), truncated: rows.size > MAX_ROWS)
  ensure
    stmt&.close
    db&.close
  end

  # 列名が空の READ は count(*) や CTE の参照で、中身は読まない。
  # 再帰 CTE は止まらなくなるので許可しない。
  def self.authorize(action, table, column, *)
    allowed = case action
    when SELECT, FUNCTION then true
    when READ then column.empty? || TABLES.include?(table)
    end
    allowed ? 0 : 1
  end
end
