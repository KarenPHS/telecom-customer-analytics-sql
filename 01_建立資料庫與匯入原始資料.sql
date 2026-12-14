-- 01_建立資料庫與匯入原始資料.sql
-- 建立分析用資料庫，將原始 CSV 原樣匯入 staging（全部先以文字存放，型別轉換在下一層處理）

IF DB_ID(N'TelecomCX') IS NULL
    CREATE DATABASE TelecomCX COLLATE Chinese_Taiwan_Stroke_CI_AS;
GO
USE TelecomCX;
GO
IF SCHEMA_ID(N'stg') IS NULL EXEC(N'CREATE SCHEMA stg');
GO

DROP TABLE IF EXISTS stg.固網銷售_raw;
CREATE TABLE stg.固網銷售_raw (
    [交易類型] NVARCHAR(100) NULL,
    [交易狀態] NVARCHAR(100) NULL,
    [訂單編號] NVARCHAR(100) NULL,
    [訂單明細序號] NVARCHAR(100) NULL,
    [合約編號] NVARCHAR(100) NULL,
    [幣別] NVARCHAR(100) NULL,
    [申辦時間] NVARCHAR(100) NULL,
    [申辦日期] NVARCHAR(100) NULL,
    [生效時間] NVARCHAR(100) NULL,
    [生效日期] NVARCHAR(100) NULL,
    [客戶編號] NVARCHAR(100) NULL,
    [客戶姓名] NVARCHAR(100) NULL,
    [性別] NVARCHAR(100) NULL,
    [年齡區間] NVARCHAR(100) NULL,
    [是否敬老樂齡] NVARCHAR(100) NULL,
    [有無配偶] NVARCHAR(100) NULL,
    [有無扶養親屬] NVARCHAR(100) NULL,
    [居住縣市] NVARCHAR(100) NULL,
    [居住區域] NVARCHAR(100) NULL,
    [加入會員日期] NVARCHAR(100) NULL,
    [在網年資(月)] NVARCHAR(100) NULL,
    [交易當下會員等級] NVARCHAR(100) NULL,
    [目前會員等級] NVARCHAR(100) NULL,
    [受理通路] NVARCHAR(100) NULL,
    [平台名稱] NVARCHAR(100) NULL,
    [受理門市編號] NVARCHAR(100) NULL,
    [受理門市名稱] NVARCHAR(100) NULL,
    [受理門市縣市] NVARCHAR(100) NULL,
    [受理業務員編號] NVARCHAR(100) NULL,
    [主產品類別] NVARCHAR(100) NULL,
    [網路服務類型] NVARCHAR(100) NULL,
    [速率] NVARCHAR(100) NULL,
    [方案代號] NVARCHAR(100) NULL,
    [方案名稱] NVARCHAR(100) NULL,
    [綁約型態] NVARCHAR(100) NULL,
    [綁約月數] NVARCHAR(100) NULL,
    [合約起始日] NVARCHAR(100) NULL,
    [合約到期日] NVARCHAR(100) NULL,
    [家用電話服務] NVARCHAR(100) NULL,
    [多門號服務] NVARCHAR(100) NULL,
    [上網安全防護] NVARCHAR(100) NULL,
    [HiCloud雲端硬碟] NVARCHAR(100) NULL,
    [數據機/設備保固] NVARCHAR(100) NULL,
    [到府技術支援] NVARCHAR(100) NULL,
    [MOD電視服務] NVARCHAR(100) NULL,
    [MOD隨選影片] NVARCHAR(100) NULL,
    [影視訂閱方案] NVARCHAR(100) NULL,
    [Wi-Fi全屋通] NVARCHAR(100) NULL,
    [智慧家庭服務] NVARCHAR(100) NULL,
    [無紙化帳單] NVARCHAR(100) NULL,
    [付款方式] NVARCHAR(100) NULL,
    [活動代碼] NVARCHAR(100) NULL,
    [活動名稱] NVARCHAR(100) NULL,
    [活動類型] NVARCHAR(100) NULL,
    [折扣方式] NVARCHAR(100) NULL,
    [活動折扣百分比] NVARCHAR(100) NULL,
    [折扣前月租] NVARCHAR(100) NULL,
    [折扣金額] NVARCHAR(100) NULL,
    [折扣後月租] NVARCHAR(100) NULL,
    [加值服務費] NVARCHAR(100) NULL,
    [稅額] NVARCHAR(100) NULL,
    [應繳總額] NVARCHAR(100) NULL,
    [累計繳費] NVARCHAR(100) NULL,
    [成本金額] NVARCHAR(100) NULL,
    [毛利] NVARCHAR(100) NULL,
    [毛利率] NVARCHAR(100) NULL,
    [是否流失退租] NVARCHAR(100) NULL,
    [退租申請日期] NVARCHAR(100) NULL,
    [退租原因代碼] NVARCHAR(100) NULL,
    [退租原因] NVARCHAR(100) NULL,
    [挽留結果] NVARCHAR(100) NULL
);
GO

-- CSV：UTF-8 無 BOM、LF 換行、無引號；路徑改成自己的位置
DECLARE @csv NVARCHAR(400) = N'E:\PowerBI 相關\中華電信\固網銷售資料.csv';
EXEC (N'BULK INSERT stg.固網銷售_raw
FROM ''' + @csv + N'''
WITH (FORMAT = ''CSV'', FIRSTROW = 2, CODEPAGE = ''65001'',
      FIELDTERMINATOR = '','', ROWTERMINATOR = ''0x0a'', TABLOCK);');
GO

SELECT COUNT(*) AS 匯入筆數 FROM stg.固網銷售_raw;
GO