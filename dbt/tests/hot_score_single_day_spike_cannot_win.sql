-- Hồi quy cho lỗi thật đã gặp: Mũi Cà Mau từng đứng hạng 1 chỉ vì một ngày đột biến (72 lượt xem trên mức nền ~20).
-- Một địa điểm có mức quan tâm thuộc nhóm thấp nhất (dưới phân vị min_attention_pct) không được đứng trong top 10, cả tuần lẫn tháng.
--
-- Phân vị phải tính trên đúng tập mà cổng trong macros/hot_score.sql dùng: MỌI điểm có lượt xem Wikipedia ở ngày mốc, với mức quan tâm
-- chưa làm tròn. Không lấy level_7d / level_30d từ mart: các cột đó chỉ có giá trị cho điểm ĐÃ qua cổng, nên phân vị tính trên chúng
-- là phân vị trong nhóm đã lọc và luôn có điểm rơi xuống đáy (lỗi chạy theo lịch 20-26/11 với ly-son, 22/10, 23/10 với Mũi Né).
-- Cửa sổ 7 và 30 ngày khớp với fct_hot_score và fct_hot_score_month; fct_place_daily_signals có đủ một dòng mỗi ngày nên
-- "rows between N preceding" trong macro tương đương N+1 ngày lịch.
with levels as (
    select place_id, date, wiki_views,
           avg(wiki_views) over (partition by place_id order by date rows between 6 preceding and current row)  as level_7d,
           avg(wiki_views) over (partition by place_id order by date rows between 29 preceding and current row) as level_30d
    from {{ ref('fct_place_daily_signals') }}
),

gate_week as (
    select place_id, percent_rank() over (order by level_7d) as level_pct
    from levels
    where wiki_views is not null and date = (select max(date) from {{ ref('fct_hot_score') }})
),

gate_month as (
    select place_id, percent_rank() over (order by level_30d) as level_pct
    from levels
    where wiki_views is not null and date = (select max(date) from {{ ref('fct_hot_score_month') }})
)

select m.place_id, m.hot_rank as rank, m.level_7d as level, g.level_pct, 'tuan' as kind
from {{ ref('mart_hot_places_latest') }} m
join gate_week g using (place_id)
where m.hot_rank <= 10 and g.level_pct < {{ var('min_attention_pct') }}

union all

select m.place_id, m.hot_rank_30d, m.level_30d, g.level_pct, 'thang'
from {{ ref('mart_hot_places_latest') }} m
join gate_month g using (place_id)
where m.hot_rank_30d <= 10 and g.level_pct < {{ var('min_attention_pct') }}
