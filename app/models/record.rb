class Record < ApplicationRecord
  belongs_to :page
  belongs_to :project, optional: true

  enum :kind, { activity: "activity", note: "note" }

  scope :activities, -> { where(kind: "activity") }

  before_save :join_matching_project, if: -> { activity? && project_id.nil? && (new_record? || what_changed?) }
  before_save :guess_blank_category, if: -> { activity? && category.blank? }
  before_save :follow_owner_category

  # これ未満は当たらないので何も返さない
  SIMILARITY = 0.3

  def duration_minutes
    return nil unless start_time
    return nil unless end_time

    ((end_time - start_time) / 60).to_i
  end

  # 過去に書いたものから、文字bigramが近いものを探してカテゴリを引く
  def join_matching_project
    self.project = Project.matching(self)
  end

  # スマホでは欄を離れず保存することがあるので、保存するときにも埋める
  def guess_blank_category
    self.category = Record.guess_category(what)
  end

  # プロジェクトやルーティンの行は、そのカテゴリに揃える
  def follow_owner_category
    owner = project || PlannerList.routines.find { _1.matches?(self) }
    self.category = owner.category if owner&.category.present?
  end

  def self.guess_category(text)
    target = bigrams(text)
    return if target.empty?

    score, _, category = known_categories.map { |what, cat, count|
      [ dice(target, bigrams(what)), count, cat ]
    }.max

    category if score && score >= SIMILARITY
  end

  def self.known_categories
    activities.where.not(category: [ nil, "" ]).where.not(what: [ nil, "" ])
              .group(:what, :category).count
              .map { |(what, category), count| [ what, category, count ] }
  end

  # 「昼食（もりかわ。チキンカツ…）」の括弧の中は比べない
  def self.bigrams(text)
    text = text.to_s.gsub(/[（(][^）)]*[）)]?/, "").presence || text.to_s
    word = text.downcase.gsub(/\s+/, "")
    return Set.new if word.empty?
    return Set[word] if word.length == 1

    (0...word.length - 1).map { |i| word[i, 2] }.to_set
  end

  def self.dice(a, b)
    2.0 * (a & b).size / (a.size + b.size)
  end

  private_class_method :known_categories, :bigrams, :dice
end
