-- 04_分析查詢_KPI_客群_流失_潛在客戶.sql
-- 儀表板每一頁背後的分析問題，用 SQL 直接回答（Power BI 量值的 SQL 版本）
-- 指標定義：
--   流失率       ＝ 退租客數 ÷ 總客數
--   綁售率       ＝ 寬頻申辦中同時綁全屋 Wi-Fi(Mesh) 的比例
--   綁任一加值率 ＝ 寬頻申辦中至少加購 1 項加值服務的比例
--   每單加購項數 ＝ 寬頻申辦的加值件數合計 ÷ 寬頻申辦量（分子分母都只算寬頻）

USE TelecomCX;
GO

/* =========================================================
   1. 整體 KPI
   ========================================================= */
SELECT
    COUNT(*)                                                         AS [交易筆數],
    COUNT(DISTINCT [客戶編號])                                       AS [總客數],
    SUM([折扣後月租])                                                AS [月營收],
    CAST(AVG(CAST([折扣後月租] AS DECIMAL(12,2))) AS DECIMAL(10,1))  AS [ARPU],
    CAST(1.0 * SUM([毛利]) / SUM([折扣後月租]) AS DECIMAL(5,3))      AS [毛利率],
    SUM([是否寬頻])                                                  AS [寬頻申辦量],
    CAST(1.0 * SUM(CASE WHEN [是否寬頻] = 1 AND [全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END)
             / NULLIF(SUM([是否寬頻]), 0) AS DECIMAL(5,3))           AS [綁售率],
    CAST(1.0 * SUM(CASE WHEN [是否寬頻] = 1 AND [加值件數] > 0 THEN 1 ELSE 0 END)
             / NULLIF(SUM([是否寬頻]), 0) AS DECIMAL(5,3))           AS [綁任一加值率],
    CAST(1.0 * SUM(CASE WHEN [是否寬頻] = 1 THEN [加值件數] ELSE 0 END) / NULLIF(SUM([是否寬頻]), 0) AS DECIMAL(5,2)) AS [每單加購項數],
    CAST(1.0 * COUNT(DISTINCT CASE WHEN [是否流失退租] = N'是' THEN [客戶編號] END)
             / COUNT(DISTINCT [客戶編號]) AS DECIMAL(5,3))           AS [流失率],
    SUM(CASE WHEN [是否流失退租] = N'是' THEN [折扣後月租] ELSE 0 END) AS [流失月營收損失]
FROM dbo.vw_客戶分析寬表;
GO

/* =========================================================
   2. 客戶輪廓：哪個客群流失最高？跟整體差多少？
   用視窗函數把「整體流失率」帶進每一列，直接算出差距並排名
   ========================================================= */
WITH g AS (
    SELECT [年齡區間],
           COUNT(DISTINCT [客戶編號]) AS [客數],
           COUNT(DISTINCT CASE WHEN [是否流失退租] = N'是' THEN [客戶編號] END) AS [流失客數],
           AVG(CAST([折扣後月租] AS DECIMAL(12,2))) AS [ARPU]
    FROM dbo.vw_客戶分析寬表
    GROUP BY [年齡區間]
)
SELECT [年齡區間], [客數], [流失客數],
       CAST(1.0 * [流失客數] / [客數] AS DECIMAL(5,3))                                    AS [流失率],
       CAST(1.0 * SUM([流失客數]) OVER () / SUM([客數]) OVER () AS DECIMAL(5,3))          AS [整體流失率],
       CAST(1.0 * [流失客數] / [客數] - 1.0 * SUM([流失客數]) OVER () / SUM([客數]) OVER () AS DECIMAL(5,3)) AS [與整體差距],
       RANK() OVER (ORDER BY 1.0 * [流失客數] / [客數] DESC)                              AS [流失排名],
       CAST([ARPU] AS DECIMAL(10,1)) AS [ARPU]
FROM g
ORDER BY [年齡區間];
GO

-- 其他輪廓維度一次看：GROUPING SETS 一個查詢產出多個維度的流失率與 ARPU
SELECT
    CASE WHEN GROUPING([在網年資分組]) = 0 THEN N'在網年資'
         WHEN GROUPING([家庭型態])     = 0 THEN N'家庭型態'
         WHEN GROUPING([交易當下會員等級]) = 0 THEN N'會員等級'
         WHEN GROUPING([網路服務類型]) = 0 THEN N'網路服務類型' END AS [維度],
    COALESCE([在網年資分組], [家庭型態], [交易當下會員等級], [網路服務類型]) AS [分組],
    COUNT(DISTINCT [客戶編號]) AS [客數],
    CAST(1.0 * COUNT(DISTINCT CASE WHEN [是否流失退租] = N'是' THEN [客戶編號] END)
             / COUNT(DISTINCT [客戶編號]) AS DECIMAL(5,3)) AS [流失率],
    CAST(AVG(CAST([折扣後月租] AS DECIMAL(12,2))) AS DECIMAL(10,1)) AS [ARPU]
FROM dbo.vw_客戶分析寬表
GROUP BY GROUPING SETS (([在網年資分組]), ([家庭型態]), ([交易當下會員等級]), ([網路服務類型]))
ORDER BY [維度], [流失率] DESC;
GO

/* =========================================================
   3. 加值滲透：每月綁售率趨勢、月增率、近 12 個月滾動綁售率
   ========================================================= */
WITH m AS (
    SELECT DATEFROMPARTS(YEAR([申辦日期]), MONTH([申辦日期]), 1) AS [申辦月],
           SUM([是否寬頻]) AS [寬頻申辦量],
           SUM(CASE WHEN [是否寬頻] = 1 AND [全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END) AS [綁售件數]
    FROM dbo.vw_客戶分析寬表
    GROUP BY DATEFROMPARTS(YEAR([申辦日期]), MONTH([申辦日期]), 1)
)
SELECT [申辦月], [寬頻申辦量], [綁售件數],
       CAST(1.0 * [綁售件數] / NULLIF([寬頻申辦量], 0) AS DECIMAL(5,3)) AS [綁售率],
       LAG([寬頻申辦量]) OVER (ORDER BY [申辦月]) AS [上月寬頻申辦量],
       CAST(1.0 * ([寬頻申辦量] - LAG([寬頻申辦量]) OVER (ORDER BY [申辦月]))
                / NULLIF(LAG([寬頻申辦量]) OVER (ORDER BY [申辦月]), 0) AS DECIMAL(6,3)) AS [申辦量MoM],
       CAST(1.0 * SUM([綁售件數])  OVER (ORDER BY [申辦月] ROWS BETWEEN 11 PRECEDING AND CURRENT ROW)
                / NULLIF(SUM([寬頻申辦量]) OVER (ORDER BY [申辦月] ROWS BETWEEN 11 PRECEDING AND CURRENT ROW), 0)
            AS DECIMAL(5,3)) AS [近12月滾動綁售率]
FROM m
ORDER BY [申辦月];
GO

-- 通路比較：哪個通路綁售率最低、最值得輔導（寬頻申辦量太少的通路不排名，避免小樣本誤判）
SELECT [受理通路],
       SUM([是否寬頻]) AS [寬頻申辦量],
       CAST(1.0 * SUM(CASE WHEN [是否寬頻] = 1 AND [全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END)
                / NULLIF(SUM([是否寬頻]), 0) AS DECIMAL(5,3)) AS [綁售率],
       CAST(1.0 * SUM(CASE WHEN [是否寬頻] = 1 THEN [加值件數] ELSE 0 END) / NULLIF(SUM([是否寬頻]), 0) AS DECIMAL(5,2)) AS [每單加購項數],
       RANK() OVER (ORDER BY 1.0 * SUM(CASE WHEN [是否寬頻] = 1 AND [全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END)
                             / NULLIF(SUM([是否寬頻]), 0)) AS [綁售率由低到高]
FROM dbo.vw_客戶分析寬表
GROUP BY [受理通路]
HAVING SUM([是否寬頻]) >= 30
ORDER BY [綁售率由低到高];
GO

/* =========================================================
   4. 流失與留存
   ========================================================= */
-- 退租原因分布（代碼已在 02 以文字重新編碼）與占比
SELECT r.[退租原因代碼], r.[退租原因],
       COUNT(*) AS [退租客數],
       CAST(1.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,3)) AS [占比],
       SUM(CASE WHEN w.[挽留結果] = N'未進行挽留' THEN 1 ELSE 0 END) AS [未挽留客數]
FROM dbo.vw_客戶分析寬表 w
JOIN dbo.vw_退租原因維度 r ON r.[退租原因代碼] = w.[退租原因代碼]
WHERE w.[是否流失退租] = N'是'
GROUP BY r.[退租原因代碼], r.[退租原因]
ORDER BY [退租客數] DESC;
GO

-- 挽留成效：退租客中有多少根本沒被挽留
SELECT [挽留結果], COUNT(*) AS [客數],
       CAST(1.0 * COUNT(*) / SUM(COUNT(*)) OVER () AS DECIMAL(5,3)) AS [占比]
FROM dbo.vw_客戶分析寬表
WHERE [是否流失退租] = N'是'
GROUP BY [挽留結果]
ORDER BY [客數] DESC;
GO

-- 綁約與加值對流失的影響
SELECT N'綁約型態' AS [維度], [綁約型態] AS [分組], COUNT(DISTINCT [客戶編號]) AS [客數],
       CAST(1.0 * COUNT(DISTINCT CASE WHEN [是否流失退租] = N'是' THEN [客戶編號] END)
                / COUNT(DISTINCT [客戶編號]) AS DECIMAL(5,3)) AS [流失率]
FROM dbo.vw_客戶分析寬表 GROUP BY [綁約型態]
UNION ALL
SELECT N'有無加值', [有無加值加購], COUNT(DISTINCT [客戶編號]),
       CAST(1.0 * COUNT(DISTINCT CASE WHEN [是否流失退租] = N'是' THEN [客戶編號] END)
                / COUNT(DISTINCT [客戶編號]) AS DECIMAL(5,3))
FROM dbo.vw_客戶分析寬表 GROUP BY [有無加值加購]
ORDER BY [維度], [流失率] DESC;
GO

/* =========================================================
   5. 潛在客戶挖掘
   ========================================================= */
-- 名單類型 × 建議動作，含各類型小計與總計（ROLLUP）
SELECT ISNULL([名單類型], N'＊全部名單')                                          AS [名單類型],
       CASE WHEN GROUPING([建議動作]) = 1 AND GROUPING([名單類型]) = 0 THEN N'＊小計'
            ELSE [建議動作] END                                                  AS [建議動作],
       COUNT(*)          AS [客數],
       SUM([折扣後月租]) AS [月營收]
FROM dbo.vw_潛在客戶名單
GROUP BY ROLLUP ([名單類型], [建議動作])
ORDER BY GROUPING([名單類型]), [名單類型], GROUPING([建議動作]), [客數] DESC;
GO

-- 月租轉綁約可保營收估算：月租在網客數 ×（月租型流失率 − 綁約 2 年流失率）× 月租在網 ARPU
WITH r AS (
    SELECT
        SUM(CASE WHEN [合約到期狀態] = N'月租型(無約)' THEN 1 ELSE 0 END) AS [月租在網客數],
        AVG(CASE WHEN [合約到期狀態] = N'月租型(無約)' THEN CAST([折扣後月租] AS FLOAT) END) AS [月租在網ARPU],
        1.0 * SUM(CASE WHEN [綁約型態] = N'月租型'  AND [是否流失退租] = N'是' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN [綁約型態] = N'月租型'  THEN 1 ELSE 0 END), 0) AS [月租型流失率],
        1.0 * SUM(CASE WHEN [綁約型態] = N'綁約2年' AND [是否流失退租] = N'是' THEN 1 ELSE 0 END)
            / NULLIF(SUM(CASE WHEN [綁約型態] = N'綁約2年' THEN 1 ELSE 0 END), 0) AS [綁約2年流失率]
    FROM dbo.vw_客戶分析寬表
)
SELECT [月租在網客數],
       CAST([月租型流失率]  AS DECIMAL(5,3)) AS [月租型流失率],
       CAST([綁約2年流失率] AS DECIMAL(5,3)) AS [綁約2年流失率],
       CAST([月租在網ARPU]  AS DECIMAL(10,1)) AS [月租在網ARPU],
       CAST([月租在網客數] * ([月租型流失率] - [綁約2年流失率]) * [月租在網ARPU] AS DECIMAL(12,0)) AS [可保月營收]
FROM r;
GO

-- 客群機會矩陣：年齡 × 網路類型，找「綁售率低於平均、又有很多人可推」的客群
WITH g AS (
    SELECT [年齡區間], [網路服務類型],
           SUM([是否寬頻]) AS [寬頻申辦量],
           SUM(CASE WHEN [是否寬頻] = 1 AND [全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END) AS [綁售件數],
           COUNT(DISTINCT CASE WHEN [是否寬頻] = 1 AND [是否流失退租] = N'否' AND [全屋Wi-Fi(Mesh)] = N'否'
                               THEN [客戶編號] END) AS [加值升級潛在客數]
    FROM dbo.vw_客戶分析寬表
    WHERE [是否寬頻] = 1
    GROUP BY [年齡區間], [網路服務類型]
)
SELECT [年齡區間], [網路服務類型], [寬頻申辦量], [加值升級潛在客數],
       CAST(1.0 * [綁售件數] / [寬頻申辦量] AS DECIMAL(5,3)) AS [綁售率],
       CAST(1.0 * SUM([綁售件數]) OVER () / SUM([寬頻申辦量]) OVER () AS DECIMAL(5,3)) AS [平均綁售率],
       CASE WHEN 1.0 * [綁售件數] / [寬頻申辦量] < 1.0 * SUM([綁售件數]) OVER () / SUM([寬頻申辦量]) OVER ()
            THEN N'優先推' ELSE N'' END AS [機會]
FROM g
ORDER BY [機會] DESC, [加值升級潛在客數] DESC;
GO

-- 外撥名單前 20 筆（完整名單：SELECT * FROM dbo.vw_潛在客戶名單 ORDER BY 優先順序）
SELECT TOP (20) *
FROM dbo.vw_潛在客戶名單
ORDER BY [優先順序];
GO
