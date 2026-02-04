
--Analysis**************************************************************************
/*==============================================================
  TASK 7 — Executive Ranking: Profitability + Service + Avg Delay per Trip
  Inputs:
    #ShipLocMonth (Task 1)
    #TripLocMonth (Task 5)

  Adds:
    AvgDelayPerTrip = TotalDelayMinutes / Trips
  Output:
    Top 10 locations with LocationKey included
==============================================================*/

------------------------------------------------------------
-- 1) Aggregate shipment KPI temp table to location level
------------------------------------------------------------
IF OBJECT_ID('tempdb..#LocScore') IS NOT NULL
    DROP TABLE #LocScore;

SELECT
    LocationKey,
    Location,
    CAST(SUM(Tons)   AS decimal(18,2)) AS ShipTons,
    CAST(SUM(Margin) AS decimal(18,2)) AS ShipMargin,
    CAST(100.0 * SUM(Margin) / NULLIF(SUM(Sales), 0) AS decimal(10,2)) AS ShipMarginPct
INTO #LocScore
FROM #ShipLocMonth
GROUP BY LocationKey, Location;


------------------------------------------------------------
-- 2) Aggregate trip KPI temp table to location level
------------------------------------------------------------
IF OBJECT_ID('tempdb..#LocTripScore') IS NOT NULL
    DROP TABLE #LocTripScore;

SELECT
    LocationKey,
    Location,
    SUM(Trips) AS Trips,

    -- Weighted OnTimeRate across months (weights = Trips)
    CAST(
        SUM(CAST(Trips AS decimal(18,6)) * CAST(OnTimeRatePct AS decimal(18,6)))
        / NULLIF(SUM(CAST(Trips AS decimal(18,6))), 0)
        AS decimal(10,2)
    ) AS OnTimeRate,

    -- Weighted AvgCycle across months (ignore NULL cycle months)
    CAST(
        SUM(CASE WHEN AvgCycleMinutes IS NULL THEN 0
                 ELSE CAST(Trips AS decimal(18,6)) * CAST(AvgCycleMinutes AS decimal(18,6)) END)
        / NULLIF(SUM(CASE WHEN AvgCycleMinutes IS NULL THEN 0 ELSE CAST(Trips AS decimal(18,6)) END), 0)
        AS decimal(18,2)
    ) AS AvgCycle
INTO #LocTripScore
FROM #TripLocMonth
GROUP BY LocationKey, Location;


------------------------------------------------------------
-- 2B) Total Delay Minutes per location (2025)
------------------------------------------------------------
IF OBJECT_ID('tempdb..#LocDelayScore') IS NOT NULL
    DROP TABLE #LocDelayScore;

SELECT
    td.LocationKey,
    TotalDelayMinutes = CAST(SUM(COALESCE(td.DelayMinutes, 0)) AS decimal(18,2))
INTO #LocDelayScore
FROM Recy.factTransportDelays td
JOIN Recy.dimDate d
    ON d.DateKey = td.DateKey
WHERE d.[Year] = 2025
GROUP BY td.LocationKey;


------------------------------------------------------------
-- 3) Join the score tables and rank locations
------------------------------------------------------------
WITH Scorecard AS (
    SELECT
        s.LocationKey,
        s.Location,
        s.ShipTons,
        s.ShipMargin,
        s.ShipMarginPct,
        t.Trips,
        t.OnTimeRate,
        t.AvgCycle,

        -- Delay metrics
        d.TotalDelayMinutes,
        AvgDelayPerTrip = CAST(
            COALESCE(d.TotalDelayMinutes, 0)
            / NULLIF(CAST(t.Trips AS decimal(18,2)), 0)
            AS decimal(18,2)
        ),

        DENSE_RANK() OVER (ORDER BY s.ShipMargin DESC) AS RankProfit,
        DENSE_RANK() OVER (ORDER BY t.OnTimeRate DESC) AS RankService
    FROM #LocScore s
    JOIN #LocTripScore t
        ON t.LocationKey = s.LocationKey
    LEFT JOIN #LocDelayScore d
        ON d.LocationKey = s.LocationKey
)

------------------------------------------------------------
-- 4) Final Output
------------------------------------------------------------
SELECT TOP (10)
    LocationKey,
    Location,
    ShipTons,
    ShipMargin,
    ShipMarginPct,
    Trips,
    OnTimeRate,
    AvgCycle,
    TotalDelayMinutes,
    AvgDelayPerTrip,
    RankProfit,
    RankService
	FROM Scorecard
ORDER BY
    
    RankProfit,
	RankService,
    Location;


/*==============================================================
  TASK 7 — Executive Ranking (Weighted Score)
  Weighted composite score using:
    RankProfit  (higher margin is better)
    RankService (higher on-time is better)
    RankDelay   (lower AvgDelayPerTrip is better)

  Weights (edit if your rubric specifies different):
    Profit  = 0.50
    Service = 0.30
    Delay   = 0.20

  Output: Top 10 locations ordered by WeightedScore (lowest is best)
==============================================================*/

------------------------------------------------------------
-- 1) Aggregate shipment KPI temp table to location level
------------------------------------------------------------
IF OBJECT_ID('tempdb..#LocScore') IS NOT NULL
    DROP TABLE #LocScore;

SELECT
    LocationKey,
    Location,
    CAST(SUM(Tons)   AS decimal(18,2)) AS ShipTons,
    CAST(SUM(Margin) AS decimal(18,2)) AS ShipMargin,
    CAST(100.0 * SUM(Margin) / NULLIF(SUM(Sales), 0) AS decimal(10,2)) AS ShipMarginPct
INTO #LocScore
FROM #ShipLocMonth
GROUP BY LocationKey, Location;


------------------------------------------------------------
-- 2) Aggregate trip KPI temp table to location level
------------------------------------------------------------
IF OBJECT_ID('tempdb..#LocTripScore') IS NOT NULL
    DROP TABLE #LocTripScore;

SELECT
    LocationKey,
    Location,
    SUM(Trips) AS Trips,

    -- Weighted OnTimeRate across months (weights = Trips)
    CAST(
        SUM(CAST(Trips AS decimal(18,6)) * CAST(OnTimeRatePct AS decimal(18,6)))
        / NULLIF(SUM(CAST(Trips AS decimal(18,6))), 0)
        AS decimal(10,2)
    ) AS OnTimeRate,

    -- Weighted AvgCycle across months (ignore NULL cycle months)
    CAST(
        SUM(CASE WHEN AvgCycleMinutes IS NULL THEN 0
                 ELSE CAST(Trips AS decimal(18,6)) * CAST(AvgCycleMinutes AS decimal(18,6)) END)
        / NULLIF(SUM(CASE WHEN AvgCycleMinutes IS NULL THEN 0 ELSE CAST(Trips AS decimal(18,6)) END), 0)
        AS decimal(18,2)
    ) AS AvgCycle
INTO #LocTripScore
FROM #TripLocMonth
GROUP BY LocationKey, Location;


------------------------------------------------------------
-- 2B) Total Delay Minutes per location (2025)
--     (AvgDelayPerTrip computed later as TotalDelayMinutes / Trips)
------------------------------------------------------------
IF OBJECT_ID('tempdb..#LocDelayScore') IS NOT NULL
    DROP TABLE #LocDelayScore;

SELECT
    td.LocationKey,
    TotalDelayMinutes = CAST(SUM(COALESCE(td.DelayMinutes, 0)) AS decimal(18,2))
INTO #LocDelayScore
FROM Recy.factTransportDelays td
JOIN Recy.dimDate d
    ON d.DateKey = td.DateKey
WHERE d.[Year] = 2025
GROUP BY td.LocationKey;


------------------------------------------------------------
-- 3) Build scorecard with ranks + weighted score
------------------------------------------------------------
WITH Base AS (
    SELECT
        s.LocationKey,
        s.Location,
        s.ShipTons,
        s.ShipMargin,
        s.ShipMarginPct,
        t.Trips,
        t.OnTimeRate,
        t.AvgCycle,

        d.TotalDelayMinutes,
        AvgDelayPerTrip = CAST(
            COALESCE(d.TotalDelayMinutes, 0)
            / NULLIF(CAST(t.Trips AS decimal(18,2)), 0)
            AS decimal(18,2)
        )
    FROM #LocScore s
    JOIN #LocTripScore t
        ON t.LocationKey = s.LocationKey
    LEFT JOIN #LocDelayScore d
        ON d.LocationKey = s.LocationKey
),
Ranked AS (
    SELECT
        *,
        RankProfit  = DENSE_RANK() OVER (ORDER BY ShipMargin DESC),
        RankService = DENSE_RANK() OVER (ORDER BY OnTimeRate DESC),
        -- Lower delay is better; push NULL delays to bottom (worst)
        RankDelay   = DENSE_RANK() OVER (
            ORDER BY CASE WHEN AvgDelayPerTrip IS NULL THEN 1 ELSE 0 END,
                     AvgDelayPerTrip ASC
        )
    FROM Base
),
Scored AS (
    SELECT
        *,
        WeightedScore = CAST(
              0.50 * CAST(RankProfit  AS decimal(18,6))
            + 0.30 * CAST(RankService AS decimal(18,6))
            + 0.20 * CAST(RankDelay   AS decimal(18,6))
            AS decimal(18,4)
        )
    FROM Ranked
)
SELECT TOP (15)
    LocationKey,
    Location,
    ShipTons,
    ShipMargin,
    ShipMarginPct,
    Trips,
    OnTimeRate,
    AvgCycle,
    TotalDelayMinutes,
    AvgDelayPerTrip,
    RankProfit,
    RankService,
    RankDelay,
    WeightedScore
FROM Scored
ORDER BY
    WeightedScore ASC,   -- lowest score = best overall
    RankProfit ASC,
    RankService ASC,
    RankDelay ASC,
    Location;


