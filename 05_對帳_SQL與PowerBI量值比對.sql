-- 05_對帳_SQL與PowerBI量值比對.sql
-- SQL 算出的指標逐項跟 Power BI 儀表板上的量值比對，全部「一致」才代表兩邊邏輯相同
-- Power BI 值取自報表（資料基準日 2026-07-31，無篩選）；資料或邏輯改動後要重跑

USE TelecomCX;
GO

WITH w AS (SELECT * FROM dbo.vw_客戶分析寬表),
a AS (
    SELECT
        CAST(COUNT(*) AS FLOAT)                                                         AS 交易筆數,
        CAST(COUNT(DISTINCT [客戶編號]) AS FLOAT)                                       AS 總客數,
        CAST(SUM([折扣後月租]) AS FLOAT)                                                AS 月營收,
        AVG(CAST([折扣後月租] AS FLOAT))                                                AS ARPU,
        1.0 * SUM([毛利]) / SUM([折扣後月租])                                           AS 毛利率,
        CAST(SUM([是否寬頻]) AS FLOAT)                                                  AS 寬頻申辦量,
        1.0 * SUM(CASE WHEN [是否寬頻] = 1 AND [全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END) / SUM([是否寬頻]) AS 綁售率,
        1.0 * SUM(CASE WHEN [是否寬頻] = 1 AND [加值件數] > 0 THEN 1 ELSE 0 END) / SUM([是否寬頻])         AS 綁任一加值率,
        1.0 * SUM(CASE WHEN [是否寬頻] = 1 THEN [加值件數] ELSE 0 END) / SUM([是否寬頻])                                         AS 每單加購項數,
        1.0 * SUM(CASE WHEN [是否流失退租] = N'是' THEN 1 ELSE 0 END) / COUNT(*)        AS 流失率,
        CAST(SUM(CASE WHEN [是否流失退租] = N'是' THEN [折扣後月租] ELSE 0 END) AS FLOAT) AS 流失月營收損失,
        1.0 * SUM(CASE WHEN [是否流失退租] = N'是' AND [挽留結果] = N'未進行挽留' THEN 1 ELSE 0 END)
            / SUM(CASE WHEN [是否流失退租] = N'是' THEN 1 ELSE 0 END)                   AS 未挽留占比,
        CAST(SUM(CASE WHEN [是否流失退租] = N'否' THEN 1 ELSE 0 END) AS FLOAT)          AS 在網客數,
        CAST(SUM(CASE WHEN [是否寬頻] = 1 AND [是否流失退租] = N'否' AND [全屋Wi-Fi(Mesh)] = N'否' THEN 1 ELSE 0 END) AS FLOAT) AS 加值升級潛在客數,
        CAST(SUM(CASE WHEN [是否寬頻] = 1 AND [是否流失退租] = N'否' AND [全屋Wi-Fi(Mesh)] = N'否' AND [零加值] = 1 THEN 1 ELSE 0 END) AS FLOAT) AS 零加值潛在客數,
        CAST(SUM(CASE WHEN [合約到期狀態] = N'已過約' THEN 1 ELSE 0 END) AS FLOAT)      AS 已過約在網客數,
        CAST(SUM(CASE WHEN [合約到期狀態] = N'已過約' THEN [折扣後月租] ELSE 0 END) AS FLOAT) AS 已過約在網月營收,
        CAST(SUM(CASE WHEN [合約到期狀態] = N'已過約' AND [零加值] = 1 THEN 1 ELSE 0 END) AS FLOAT) AS 已過約零加值客數,
        CAST(SUM(CASE WHEN [合約到期狀態排序] IN (2, 3, 4) THEN 1 ELSE 0 END) AS FLOAT) AS 三個月內到期客數,
        CAST(SUM(CASE WHEN [合約到期狀態] = N'月租型(無約)' THEN 1 ELSE 0 END) AS FLOAT) AS 月租在網客數,
        CAST(SUM(CASE WHEN [名單類型] <> N'不在名單' THEN 1 ELSE 0 END) AS FLOAT)      AS 名單客數
    FROM w
),
k AS (  -- 可保營收另外算（04 的同一段邏輯）
    SELECT SUM(CASE WHEN [合約到期狀態] = N'月租型(無約)' THEN 1 ELSE 0 END)
         * ( 1.0 * SUM(CASE WHEN [綁約型態] = N'月租型'  AND [是否流失退租] = N'是' THEN 1 ELSE 0 END) / SUM(CASE WHEN [綁約型態] = N'月租型'  THEN 1 ELSE 0 END)
           - 1.0 * SUM(CASE WHEN [綁約型態] = N'綁約2年' AND [是否流失退租] = N'是' THEN 1 ELSE 0 END) / SUM(CASE WHEN [綁約型態] = N'綁約2年' THEN 1 ELSE 0 END) )
         * AVG(CASE WHEN [合約到期狀態] = N'月租型(無約)' THEN CAST([折扣後月租] AS FLOAT) END) AS 可保營收
    FROM w
),
sqlv AS (
    SELECT u.指標, u.SQL值
    FROM a
    CROSS APPLY (VALUES
        (N'交易筆數', a.交易筆數), (N'總客數', a.總客數), (N'月營收', a.月營收), (N'ARPU', a.ARPU),
        (N'毛利率', a.毛利率), (N'寬頻申辦量', a.寬頻申辦量), (N'綁售率', a.綁售率),
        (N'綁任一加值率', a.綁任一加值率), (N'每單加購項數', a.每單加購項數), (N'流失率', a.流失率),
        (N'流失月營收損失', a.流失月營收損失), (N'未挽留占比', a.未挽留占比), (N'在網客數', a.在網客數),
        (N'加值升級潛在客數', a.加值升級潛在客數), (N'零加值潛在客數', a.零加值潛在客數),
        (N'已過約在網客數', a.已過約在網客數), (N'已過約在網月營收', a.已過約在網月營收),
        (N'已過約零加值客數', a.已過約零加值客數), (N'三個月內到期客數', a.三個月內到期客數),
        (N'月租在網客數', a.月租在網客數), (N'名單客數', a.名單客數)
    ) u(指標, SQL值)
    UNION ALL
    SELECT N'月租轉綁約可保營收', 可保營收 FROM k
),
pbi AS (
    SELECT * FROM (VALUES
        (1,  N'交易筆數',           1430),
        (2,  N'總客數',             1430),
        (3,  N'月營收',             1340236),
        (4,  N'ARPU',               937.227972027972),
        (5,  N'毛利率',             0.287006169062762),
        (6,  N'寬頻申辦量',         1109),
        (7,  N'綁售率',             0.490532010820559),
        (8,  N'綁任一加值率',       0.689810640216411),
        (9,  N'每單加購項數',       2.58611361587015),
        (10, N'流失率',             0.26013986013986),
        (11, N'流失月營收損失',     348227),
        (12, N'未挽留占比',         0.529569892473118),
        (13, N'在網客數',           1058),
        (14, N'加值升級潛在客數',   418),
        (15, N'零加值潛在客數',     251),
        (16, N'已過約在網客數',     199),
        (17, N'已過約在網月營收',   181285),
        (18, N'已過約零加值客數',   71),
        (19, N'三個月內到期客數',   69),
        (20, N'月租在網客數',       276),
        (21, N'名單客數',           744),
        (22, N'月租轉綁約可保營收', 79506.5612168094)
    ) v(序, 指標, PowerBI值)
)
SELECT p.序, p.指標,
       CAST(s.SQL值      AS DECIMAL(14,4)) AS SQL值,
       CAST(p.PowerBI值  AS DECIMAL(14,4)) AS PowerBI值,
       CASE WHEN ABS(s.SQL值 - p.PowerBI值) < 0.0001 THEN N'一致' ELSE N'★不一致' END AS 結果
FROM pbi p
LEFT JOIN sqlv s ON s.指標 = p.指標
ORDER BY p.序;
GO
