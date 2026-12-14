-- 03_建立分析層_客戶分析寬表與潛在名單.sql
-- 把 Power BI 裡的計算欄（加值件數、在網年資分組、合約到期狀態、名單類型、建議動作）搬到 SQL，
-- 讓分析邏輯不綁在報表工具上：Power BI、Excel、CRM 名單匯出都讀同一份定義
-- 第一層 vw_客戶分析寬表：事實表 JOIN 四張維度表 + 衍生欄位（每位客戶一列）
-- 第二層 vw_潛在客戶名單：只留在名單上的客戶，附優先順序，可直接交給門市／客服外撥

USE TelecomCX;
GO

CREATE OR ALTER VIEW dbo.vw_客戶分析寬表 AS
WITH base AS (
    SELECT
        f.*,
        c.[客戶姓名], c.[性別], c.[年齡區間], c.[居住縣市], c.[居住區域], c.[目前會員等級],
        -- 家庭型態：配偶 × 扶養親屬 四種組合
        CASE WHEN c.[有無配偶] = N'是' THEN N'有配偶' ELSE N'無配偶' END + N'・' +
        CASE WHEN c.[有無扶養親屬] = N'是' THEN N'有扶養' ELSE N'無扶養' END AS [家庭型態],
        p.[方案名稱], p.[主產品類別], p.[網路服務類型], p.[速率],
        s.[受理門市名稱], s.[受理門市縣市], s.[店型],
        CASE WHEN p.[主產品類別] = N'固網寬頻' THEN 1 ELSE 0 END AS [是否寬頻],
        -- 8 項加值服務各算 1 件
        CASE WHEN f.[全屋Wi-Fi(Mesh)] = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[上網安全防護]     = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[雲端硬碟]         = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[到府技術支援]     = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[智慧家庭服務]     = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[多門號服務]       = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[數據機/設備保固]  = N'是' THEN 1 ELSE 0 END
      + CASE WHEN f.[電競加速方案]     = N'是' THEN 1 ELSE 0 END AS [加值件數],
        -- 基準日＝資料最後一筆申辦日，合約到期狀態都以它為準（不用 GETDATE，結果才可重現）
        MAX(f.[申辦日期]) OVER () AS [基準日]
    FROM dbo.vw_銷售事實 f
    LEFT JOIN dbo.vw_客戶維度 c ON c.[客戶編號]     = f.[客戶編號]
    LEFT JOIN dbo.vw_方案維度 p ON p.[方案編號]     = f.[方案編號]
    LEFT JOIN dbo.vw_門市維度 s ON s.[受理門市編號] = f.[受理門市編號]
),
st AS (
    SELECT b.*,
        CASE WHEN b.[加值件數] > 0 THEN N'有加值加購' ELSE N'無加值加購' END AS [有無加值加購],
        CASE WHEN ISNULL(b.[在網年資(月)], 0) < 12  THEN 1
             WHEN b.[在網年資(月)] < 36  THEN 2
             WHEN b.[在網年資(月)] < 60  THEN 3
             WHEN b.[在網年資(月)] < 120 THEN 4
             ELSE 5 END AS [在網年資分組排序],
        -- 合約到期狀態排序：1＝已過約、2~4＝未來 1~3 個月到期、7＝3 個月後到期、8＝月租無約、9＝已退租
        CASE WHEN b.[是否流失退租] = N'是'                             THEN 9
             WHEN b.[合約到期日] IS NULL                               THEN 8
             WHEN b.[合約到期日] <= b.[基準日]                         THEN 1
             WHEN b.[合約到期日] <= DATEADD(MONTH, 3, b.[基準日])      THEN 1 + DATEDIFF(MONTH, b.[基準日], b.[合約到期日])
             ELSE 7 END AS [合約到期狀態排序],
        CASE WHEN b.[是否寬頻] = 1 AND b.[全屋Wi-Fi(Mesh)] = N'否' THEN 1 ELSE 0 END AS [寬頻未綁WiFi],
        CASE WHEN ISNULL(b.[加值服務費], 0) = 0 THEN 1 ELSE 0 END AS [零加值]
    FROM base b
),
lst AS (
    SELECT st.*,
        CASE [在網年資分組排序] WHEN 1 THEN N'未滿1年' WHEN 2 THEN N'1-3年' WHEN 3 THEN N'3-5年'
                                WHEN 4 THEN N'5-10年' ELSE N'10年以上' END AS [在網年資分組],
        CASE [合約到期狀態排序]
             WHEN 9 THEN N'已退租'
             WHEN 8 THEN N'月租型(無約)'
             WHEN 7 THEN N'在約(3個月後到期)'
             WHEN 1 THEN N'已過約'
             ELSE FORMAT([合約到期日], 'yyyy-MM') + N' 到期' END AS [合約到期狀態],
        -- 名單類型：依優先序判斷，一位客戶只落在一類
        CASE WHEN [合約到期狀態排序] = 9  THEN N'不在名單'
             WHEN [合約到期狀態排序] = 1  THEN N'續約挽留（已過約）'
             WHEN [合約到期狀態排序] <= 4 THEN N'續約挽留（3個月內到期）'
             WHEN [合約到期狀態排序] = 8  THEN N'月租轉綁約'
             WHEN [寬頻未綁WiFi] = 1      THEN N'加值升級'
             ELSE N'不在名單' END AS [名單類型]
    FROM st
)
SELECT lst.*,
    -- 建議動作：主動作 + 順便推的加值（寬頻沒綁 Wi-Fi 才加；完全沒加值的先推體驗方案）
    CASE [名單類型]
        WHEN N'續約挽留（已過約）'      THEN N'重新綁約'
        WHEN N'續約挽留（3個月內到期）' THEN N'續約'
        WHEN N'月租轉綁約'              THEN N'轉綁約優惠'
        WHEN N'加值升級'                THEN CASE WHEN [零加值] = 1 THEN N'首次加值體驗' ELSE N'推薦全屋 Wi-Fi' END
    END
    + CASE WHEN [名單類型] IN (N'續約挽留（已過約）', N'續約挽留（3個月內到期）', N'月租轉綁約') AND [寬頻未綁WiFi] = 1
           THEN CASE WHEN [零加值] = 1 THEN N'＋首次加值體驗' ELSE N'＋全屋 Wi-Fi' END
           ELSE N'' END AS [建議動作]
FROM lst;
GO

-- 潛在客戶名單：給業務單位的外撥清單
-- 優先順序：已過約（隨時可能被攜出）→ 3 個月內到期 → 月租轉綁約 → 加值升級；同類型內月租高的先打
CREATE OR ALTER VIEW dbo.vw_潛在客戶名單 AS
SELECT
    ROW_NUMBER() OVER (
        ORDER BY CASE [名單類型]
                     WHEN N'續約挽留（已過約）'      THEN 1
                     WHEN N'續約挽留（3個月內到期）' THEN 2
                     WHEN N'月租轉綁約'              THEN 3
                     ELSE 4 END,
                 [折扣後月租] DESC, [客戶編號]) AS [優先順序],
    [客戶編號], [客戶姓名], [年齡區間], [居住縣市],
    [網路服務類型], [方案名稱], [綁約型態], [合約到期日], [合約到期狀態],
    [折扣後月租], [加值件數], [在網年資(月)],
    [名單類型], [建議動作]
FROM dbo.vw_客戶分析寬表
WHERE [名單類型] <> N'不在名單';
GO
