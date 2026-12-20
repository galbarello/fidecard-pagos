module Paginatable
  extend ActiveSupport::Concern

  DEFAULT_PER_PAGE = 25

  private

  def paginate(relation, per_page: DEFAULT_PER_PAGE)
    total_count = relation.count
    total_pages = [ (total_count.to_f / per_page).ceil, 1 ].max
    requested_page = params[:page].to_i
    page = requested_page < 1 ? 1 : [ requested_page, total_pages ].min

    records = relation.limit(per_page).offset((page - 1) * per_page)
    meta = {
      page: page,
      per_page: per_page,
      total_count: total_count,
      total_pages: total_pages,
      prev_page: page > 1 ? page - 1 : nil,
      next_page: page < total_pages ? page + 1 : nil
    }

    [ records, meta ]
  end
end
