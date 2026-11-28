# どこにあるかは date と week で決まる。
# 終わらなかった日のタスクは今週に、終わらなかった週のタスクは inbox に戻って見える
class Task < ApplicationRecord
  belongs_to :project, optional: true
  belongs_to :planner_list, optional: true

  attribute :estimate_minutes, MinutesType.new

  validates :content, presence: true

  before_save { self.week = date.beginning_of_week if date }
  before_create { self.category = project&.category.presence || Record.guess_category(content) if category.blank? }

  scope :ordered, -> { order(:position, :id) }
  scope :on, ->(date) { where(date: date).ordered }
  scope :left_in_week, ->(date) { where(week: date.beginning_of_week).where("date IS NULL OR date < ?", date).ordered }
  scope :inbox, ->(date) { where("week IS NULL OR week < ?", date.beginning_of_week).ordered }
  scope :planned, ->(date) { where(week: date.beginning_of_week..).order(:week, :date, :position, :id) }

  def self.next_position = maximum(:position).to_i + 1

  # その日のルーティンを一日に一度だけ今日のタスクにする。消したものは戻ってこない。
  # やらなかった前の日のルーティンは持ち越さない
  def self.copy_routines(date, page)
    setting = Setting.instance
    return if setting.routines_copied_on == date

    transaction do
      where.not(planner_list_id: nil).where(date: ...date).destroy_all
      PlannerList.on(date).reject { _1.finished_on?(page) }.each do |list|
        create!(content: list.title, date:, category: list.category, estimate_minutes: list.typical_minutes(date),
                planner_list: list, position: next_position)
      end
      setting.update!(routines_copied_on: date)
    end
  end

  # to は日付（2026-10-24）か、日を決めない行き先
  def move(to, today)
    case to
    when "today"     then update(date: today)
    when "tomorrow"  then update(date: today + 1.day)
    when "week"      then update(date: nil, week: today.beginning_of_week)
    when "next_week" then update(date: nil, week: today.next_week)
    when "inbox"     then update(date: nil, week: nil)
    when "delete"    then destroy
    else                  update(date: Date.iso8601(to))
    end
  end
end
