require "ostruct"

class CursorPaginator
  MAX_LIMIT = 100
  DEFAULT_LIMIT = 20

  def self.call(scope:, cursor:, limit:)
    parsed = limit.present? ? limit.to_i : DEFAULT_LIMIT
    limit = [ [ parsed, 1 ].max, MAX_LIMIT ].min
    scope = scope.where("id < ?", cursor) if cursor.present?

    records = scope.limit(limit + 1).to_a
    has_more = records.size > limit
    records = records.first(limit)

    OpenStruct.new(
      records: records,
      has_more: has_more,
      next_cursor: has_more ? records.last.id.to_s : nil
    )
  end
end
