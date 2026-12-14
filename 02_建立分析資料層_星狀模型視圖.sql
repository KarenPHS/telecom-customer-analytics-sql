-- 02_建立分析資料層_星狀模型視圖.sql
-- 第一層 vw_固網銷售明細：型別轉換、空值處理、排除重複客戶紀錄（CUST-DR-）、去品牌化（方案／活動／付款方式改通用名稱；單一業者特有的電視／影音服務改為通用的電競加速方案）、產生方案代理鍵
-- 第二層：1 張事實表 + 5 張維度表視圖，供 Power BI 以匯入模式讀取（日期維度在 Power BI 端產生）

USE TelecomCX;
GO

CREATE OR ALTER VIEW dbo.vw_固網銷售明細 AS
WITH typed AS (
    SELECT
    ISNULL([交易類型], N'') AS [交易類型],
    ISNULL([交易狀態], N'') AS [交易狀態],
    ISNULL([訂單編號], N'') AS [訂單編號],
    TRY_CONVERT(BIGINT, [訂單明細序號]) AS [訂單明細序號],
    ISNULL([合約編號], N'') AS [合約編號],
    ISNULL([幣別], N'') AS [幣別],
    TRY_CONVERT(DATETIME2(0), [申辦時間]) AS [申辦時間],
    TRY_CONVERT(DATE, [申辦日期]) AS [申辦日期],
    TRY_CONVERT(DATETIME2(0), [生效時間]) AS [生效時間],
    TRY_CONVERT(DATE, [生效日期]) AS [生效日期],
    ISNULL([客戶編號], N'') AS [客戶編號],
    ISNULL([客戶姓名], N'') AS [客戶姓名],
    ISNULL([性別], N'') AS [性別],
    ISNULL([年齡區間], N'') AS [年齡區間],
    ISNULL([是否敬老樂齡], N'') AS [是否敬老樂齡],
    ISNULL([有無配偶], N'') AS [有無配偶],
    ISNULL([有無扶養親屬], N'') AS [有無扶養親屬],
    ISNULL([居住縣市], N'') AS [居住縣市],
    ISNULL([居住區域], N'') AS [居住區域],
    TRY_CONVERT(DATE, [加入會員日期]) AS [加入會員日期],
    TRY_CONVERT(BIGINT, [在網年資(月)]) AS [在網年資(月)],
    ISNULL([交易當下會員等級], N'') AS [交易當下會員等級],
    ISNULL([目前會員等級], N'') AS [目前會員等級],
    ISNULL([受理通路], N'') AS [受理通路],
    ISNULL([平台名稱], N'') AS [平台名稱],
    ISNULL([受理門市編號], N'') AS [受理門市編號],
    ISNULL([受理門市名稱], N'') AS [受理門市名稱],
    ISNULL([受理門市縣市], N'') AS [受理門市縣市],
    ISNULL([受理業務員編號], N'') AS [受理業務員編號],
    ISNULL([主產品類別], N'') AS [主產品類別],
    REPLACE(ISNULL([網路服務類型], N''), N'光世代(光纖)', N'光纖') AS [網路服務類型],
    ISNULL([速率], N'') AS [速率],
    ISNULL([方案代號], N'') AS [方案代號],
    -- 去品牌化：方案名稱改為「技術 + 速率」的通用寫法
    CASE ISNULL([方案名稱], N'')
        WHEN N'HiNet ADSL 16M/3M'         THEN N'ADSL 16M/3M'
        WHEN N'HiNet VDSL 60M/20M'        THEN N'VDSL 60M/20M'
        WHEN N'光世代速在必行 100M/40M'    THEN N'光纖 100M/40M'
        WHEN N'光世代速在必行 雙向300M'    THEN N'光纖 300M/300M'
        WHEN N'光世代速在必行 雙向500M'    THEN N'光纖 500M/500M'
        WHEN N'光世代速在必行 雙向1G'      THEN N'光纖 1G/600M'
        WHEN N'光世代速在必行3.0 雙向1G'   THEN N'光纖 1G/1G'
        WHEN N'光世代速在必行 雙向2G'      THEN N'光纖 2G/1G'
        ELSE ISNULL([方案名稱], N'')
    END AS [方案名稱],
    ISNULL([綁約型態], N'') AS [綁約型態],
    TRY_CONVERT(BIGINT, [綁約月數]) AS [綁約月數],
    TRY_CONVERT(DATE, [合約起始日]) AS [合約起始日],
    TRY_CONVERT(DATE, [合約到期日]) AS [合約到期日],
    ISNULL([家用電話服務], N'') AS [家用電話服務],
    ISNULL([多門號服務], N'') AS [多門號服務],
    ISNULL([上網安全防護], N'') AS [上網安全防護],
    ISNULL([HiCloud雲端硬碟], N'') AS [雲端硬碟],
    ISNULL([數據機/設備保固], N'') AS [數據機/設備保固],
    ISNULL([到府技術支援], N'') AS [到府技術支援],
    ISNULL([Wi-Fi全屋通], N'') AS [全屋Wi-Fi(Mesh)],
    ISNULL([智慧家庭服務], N'') AS [智慧家庭服務],
    -- 原始資料的影音餐改為通用的電競加速方案（月費 199／249／270 不變，帳務金額可完整對帳）
    CASE WHEN [MOD電視服務] = N'是' THEN N'是' ELSE ISNULL([MOD電視服務], N'') END AS [電競加速方案],
    CASE ISNULL([影視訂閱方案], N'')
        WHEN N'MOD精選餐'     THEN N'標準'
        WHEN N'MOD家庭人氣餐' THEN N'進階'
        WHEN N'MOD家庭豪華餐' THEN N'旗艦'
        WHEN N''              THEN CASE WHEN [MOD電視服務] = N'無寬頻服務' THEN N'無寬頻服務' ELSE N'無' END
        ELSE N'無'
    END AS [電競加速等級],
    ISNULL([無紙化帳單], N'') AS [無紙化帳單],
    REPLACE(ISNULL([付款方式], N''), N'中華電信', N'電信') AS [付款方式],
    CASE ISNULL([活動代碼], N'') WHEN N'PROMO-HINET30' THEN N'PROMO-SPEEDUP' ELSE ISNULL([活動代碼], N'') END AS [活動代碼],
    CASE ISNULL([活動名稱], N'')
        WHEN N'HiNet30週年升速優惠' THEN N'週年慶升速優惠'
        WHEN N'光世代+MOD雙饗價'    THEN N'寬頻+加值組合價'
        ELSE ISNULL([活動名稱], N'')
    END AS [活動名稱],
    ISNULL([活動類型], N'') AS [活動類型],
    ISNULL([折扣方式], N'') AS [折扣方式],
    TRY_CONVERT(BIGINT, [活動折扣百分比]) AS [活動折扣百分比],
    TRY_CONVERT(BIGINT, [折扣前月租]) AS [折扣前月租],
    TRY_CONVERT(BIGINT, [折扣金額]) AS [折扣金額],
    TRY_CONVERT(BIGINT, [折扣後月租]) AS [折扣後月租],
    TRY_CONVERT(BIGINT, [加值服務費]) AS [加值服務費],
    TRY_CONVERT(BIGINT, [稅額]) AS [稅額],
    TRY_CONVERT(BIGINT, [應繳總額]) AS [應繳總額],
    TRY_CONVERT(BIGINT, [累計繳費]) AS [累計繳費],
    TRY_CONVERT(BIGINT, [成本金額]) AS [成本金額],
    TRY_CONVERT(BIGINT, [毛利]) AS [毛利],
    TRY_CONVERT(FLOAT, [毛利率]) AS [毛利率],
    ISNULL([是否流失退租], N'') AS [是否流失退租],
    TRY_CONVERT(DATE, [退租申請日期]) AS [退租申請日期],
    ISNULL([退租原因代碼], N'') AS [退租原因代碼],
    ISNULL([退租原因], N'') AS [退租原因],
    ISNULL([挽留結果], N'') AS [挽留結果]
    FROM stg.固網銷售_raw
)
SELECT * FROM (
    SELECT t.*,
           CAST(RIGHT(t.[訂單編號], 7) AS INT) AS [原始列序],   -- CSV 原始順序，維度取第一筆時用
           N'PLN-' + RIGHT(N'0' + CAST(DENSE_RANK() OVER (ORDER BY t.[方案名稱] COLLATE Latin1_General_BIN2) AS NVARCHAR(3)), 2) AS [方案編號]
    FROM typed t
) x
-- 資料品質：CUST-DR- 開頭的 1,296 筆是重複紀錄，沿用既有合約編號與客戶姓名、只換了客戶編號；
-- 排除後每張合約剛好一筆（1,430 筆 = 1,430 張合約），客數才不會重複計算
WHERE x.[客戶編號] NOT LIKE N'CUST-DR-%';
GO

-- 退租原因維度
-- 資料品質：原始資料同一個退租原因代碼對到 7 種不同文字（R1~R7 皆然），代碼不可信。
-- 以退租原因文字為準重新編碼（依筆數多寡 R1, R2, ...），事實表也改用重編後的代碼。
CREATE OR ALTER VIEW dbo.vw_退租原因維度 AS
SELECT N'R' + CAST(ROW_NUMBER() OVER (ORDER BY COUNT(*) DESC, [退租原因]) AS NVARCHAR(3)) AS [退租原因代碼],
       [退租原因]
FROM dbo.vw_固網銷售明細
WHERE [退租原因] <> N''
GROUP BY [退租原因];
GO

-- 事實表：每筆訂單一列，只留鍵值、日期、交易屬性與金額
CREATE OR ALTER VIEW dbo.vw_銷售事實 AS
SELECT
    [訂單編號],
    [訂單明細序號],
    [合約編號],
    [客戶編號],
    [方案編號],
    [受理門市編號],
    [受理業務員編號],
    [活動代碼],
    ISNULL(r.[退租原因代碼], N'') AS [退租原因代碼],
    [申辦時間],
    [申辦日期],
    [生效時間],
    [生效日期],
    [加入會員日期],
    [合約起始日],
    [合約到期日],
    [退租申請日期],
    [交易類型],
    [交易狀態],
    [幣別],
    [綁約型態],
    [綁約月數],
    [在網年資(月)],
    [交易當下會員等級],
    [受理通路],
    [付款方式],
    [折扣方式],
    [無紙化帳單],
    [家用電話服務],
    [多門號服務],
    [上網安全防護],
    [雲端硬碟],
    [數據機/設備保固],
    [到府技術支援],
    [全屋Wi-Fi(Mesh)],
    [智慧家庭服務],
    [電競加速方案],
    [電競加速等級],
    [是否流失退租],
    [挽留結果],
    [活動折扣百分比],
    [折扣前月租],
    [折扣金額],
    [折扣後月租],
    [加值服務費],
    [稅額],
    [應繳總額],
    [累計繳費],
    [成本金額],
    [毛利],
    [毛利率]
FROM dbo.vw_固網銷售明細 m
LEFT JOIN dbo.vw_退租原因維度 r ON r.[退租原因] = m.[退租原因];
GO

-- 客戶維度：含居住縣市的北到南排序鍵
CREATE OR ALTER VIEW dbo.vw_客戶維度 AS
WITH c AS (
    SELECT [客戶編號],[客戶姓名],[性別],[年齡區間],[是否敬老樂齡],[有無配偶],[有無扶養親屬],
           [居住縣市],[居住區域],[加入會員日期],[目前會員等級],
           ROW_NUMBER() OVER (PARTITION BY [客戶編號] ORDER BY [原始列序]) AS rn
    FROM dbo.vw_固網銷售明細
    WHERE [客戶編號] <> N''
)
SELECT c.[客戶編號],c.[客戶姓名],c.[性別],c.[年齡區間],c.[是否敬老樂齡],c.[有無配偶],c.[有無扶養親屬],
       c.[居住縣市],c.[居住區域],c.[加入會員日期],c.[目前會員等級],
       CAST(ISNULL(o.排序, 999) AS BIGINT) AS [縣市排序]
FROM c
LEFT JOIN (VALUES (N'基隆市',1),(N'台北市',2),(N'新北市',3),(N'桃園市',4),(N'新竹市',5),(N'新竹縣',6),
                  (N'苗栗縣',7),(N'台中市',8),(N'彰化縣',9),(N'雲林縣',10),(N'嘉義市',11),(N'嘉義縣',12),
                  (N'台南市',13),(N'高雄市',14),(N'屏東縣',15),(N'宜蘭縣',16),(N'花蓮縣',17),(N'台東縣',18)) o(縣市, 排序)
       ON o.縣市 = c.[居住縣市]
WHERE c.rn = 1;
GO

-- 方案維度
CREATE OR ALTER VIEW dbo.vw_方案維度 AS
SELECT DISTINCT [方案編號],[方案名稱],[主產品類別],[網路服務類型],[速率]
FROM dbo.vw_固網銷售明細
WHERE [方案編號] <> N'';
GO

-- 門市維度：含縣市排序與店型（特約＝加盟，其餘＝直營）
CREATE OR ALTER VIEW dbo.vw_門市維度 AS
WITH s AS (
    SELECT [受理門市編號],[受理門市名稱],[受理門市縣市],[受理通路],[平台名稱],
           ROW_NUMBER() OVER (PARTITION BY [受理門市編號] ORDER BY [原始列序]) AS rn
    FROM dbo.vw_固網銷售明細
    WHERE [受理門市編號] <> N''
)
SELECT s.[受理門市編號],s.[受理門市名稱],s.[受理門市縣市],s.[受理通路],s.[平台名稱],
       CAST(ISNULL(o.排序, 999) AS BIGINT) AS [縣市排序],
       CASE WHEN s.[受理通路] LIKE N'%特約%' THEN N'加盟' ELSE N'直營' END AS [店型]
FROM s
LEFT JOIN (VALUES (N'基隆市',1),(N'台北市',2),(N'新北市',3),(N'桃園市',4),(N'新竹市',5),(N'新竹縣',6),
                  (N'苗栗縣',7),(N'台中市',8),(N'彰化縣',9),(N'雲林縣',10),(N'嘉義市',11),(N'嘉義縣',12),
                  (N'台南市',13),(N'高雄市',14),(N'屏東縣',15),(N'宜蘭縣',16),(N'花蓮縣',17),(N'台東縣',18)) o(縣市, 排序)
       ON o.縣市 = s.[受理門市縣市]
WHERE s.rn = 1;
GO

-- 活動維度
CREATE OR ALTER VIEW dbo.vw_活動維度 AS
SELECT DISTINCT [活動代碼],[活動名稱],[活動類型]
FROM dbo.vw_固網銷售明細
WHERE [活動代碼] <> N'';
GO

