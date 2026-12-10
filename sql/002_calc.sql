-- What the nightly engine produced. Every row belongs to one run, so any
-- suggestion can be traced to the data date, engine version and settings behind it.

CREATE TABLE calc.Run (
    RunId          int IDENTITY PRIMARY KEY,
    DataDate       date          NOT NULL,          -- the board's "data through" date
    EngineVersion  varchar(40)   NOT NULL,          -- git commit of the engine
    SettingsJson   nvarchar(max) NOT NULL,          -- config.PatternRule and config.Setting as used
    StartedAt      datetime2(0)  NOT NULL DEFAULT SYSUTCDATETIME(),
    FinishedAt     datetime2(0)  NULL,
    Status         varchar(12)   NOT NULL DEFAULT 'running',  -- running, published, failed
    Message        nvarchar(2000) NULL
);
CREATE INDEX IX_Run_DataDate ON calc.Run (DataDate DESC) INCLUDE (Status);

-- One row per item and warehouse per run. Replaces rows.json.
CREATE TABLE calc.ItemSuggestion (
    RunId            int            NOT NULL REFERENCES calc.Run,
    ItemNumber       varchar(30)    NOT NULL,
    Warehouse        varchar(4)     NOT NULL,
    BuyerCode        varchar(10)    NOT NULL,
    Description1     nvarchar(60)   NULL,
    Description2     nvarchar(60)   NULL,
    UnitOfMeasure    varchar(4)     NULL,
    VendorNumber     varchar(10)    NULL,
    VendorName       nvarchar(60)   NULL,
    PatternClass     varchar(20)    NOT NULL,       -- after any buyer override
    PatternClassRaw  varchar(20)    NOT NULL,       -- as calculated
    Status           varchar(30)    NOT NULL,       -- Order now, Watch, OK, Above stop-buying level, Buy to order, New item: buyer review, No sales in 12 months
    Urgent           bit            NOT NULL DEFAULT 0,
    Reason           nvarchar(600)  NULL,
    -- position
    OnHand           decimal(14,3)  NOT NULL,
    Allocated        decimal(14,3)  NOT NULL,
    Backordered      decimal(14,3)  NOT NULL,
    OnOrder          decimal(14,3)  NOT NULL,
    Position         decimal(14,3)  NOT NULL,       -- as the engine used it (with or without committed)
    DaysOnHand       int            NULL,
    -- demand and lead time
    WeeklyDemand     decimal(14,3)  NOT NULL,       -- weighted
    WeeklyDemandSd   decimal(14,3)  NOT NULL,
    SaleWeeks52      tinyint        NOT NULL,
    LeadDays         decimal(7,2)   NOT NULL,
    LeadDaysSd       decimal(7,2)   NOT NULL,
    LeadTimeSource   varchar(40)    NULL,           -- item and vendor receipts, or vendor receipts
    ReviewWeeks      tinyint        NOT NULL,
    -- results
    ReorderPoint     decimal(14,3)  NOT NULL,
    StopBuyingLevel  decimal(14,3)  NOT NULL,
    OrderUpTo        decimal(14,3)  NOT NULL,
    OrderWeeks       decimal(4,1)   NOT NULL,
    RawQuantity      decimal(14,3)  NOT NULL,
    SuggestedQty     decimal(14,3)  NOT NULL,       -- after minimum and multiple
    OrderMultiple    int            NOT NULL DEFAULT 1,
    MultipleSource   varchar(10)    NOT NULL DEFAULT 'none',  -- set (by the team), est (from PO lines), none
    MultipleHits     int            NULL,           -- purchase order lines that were multiples
    MultipleLines    int            NULL,           -- purchase order lines looked at
    MinimumOrderQty  decimal(14,3)  NOT NULL DEFAULT 0,
    UnitCost         decimal(14,4)  NOT NULL,
    SuggestedValue   decimal(14,2)  NOT NULL,
    InventoryValue   decimal(14,2)  NOT NULL,
    -- context
    NextDueDate      date           NULL,
    NextDueQty       decimal(14,3)  NULL,
    LastPoDate       date           NULL,
    LastPoQty        decimal(14,3)  NULL,
    LastPoBuyer      varchar(10)    NULL,
    LastPoUser       varchar(10)    NULL,
    BuyerShare       decimal(4,3)   NULL,           -- share of the item's purchase orders under this buyer
    WeeklySpark      varchar(400)   NULL,           -- last 26 weeks, comma separated, for the chart
    CONSTRAINT PK_ItemSuggestion PRIMARY KEY (RunId, ItemNumber, Warehouse)
);
CREATE INDEX IX_ItemSuggestion_Buyer ON calc.ItemSuggestion (RunId, BuyerCode, Status) INCLUDE (Urgent, SuggestedValue);

-- Open purchase order lines with their flags. Replaces openpos.json.
CREATE TABLE calc.OpenOrderLine (
    RunId          int            NOT NULL REFERENCES calc.Run,
    Company        varchar(3)     NOT NULL,
    PoNumber       varchar(10)    NOT NULL,
    LineNumber     varchar(5)     NOT NULL,
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    VendorNumber   varchar(10)    NOT NULL,
    VendorName     nvarchar(60)   NULL,
    BuyerCode      varchar(10)    NULL,
    EnteredBy      varchar(10)    NULL,
    OrderDate      date           NOT NULL,
    DueDate        date           NULL,
    QtyOrdered     decimal(14,3)  NOT NULL,
    QtyReceived    decimal(14,3)  NOT NULL,
    LastReceipt    date           NULL,
    QtyOpen        decimal(14,3)  NOT NULL,
    OpenValue      decimal(14,2)  NOT NULL,
    DaysLate       int            NOT NULL DEFAULT 0,
    CoverDays      int            NULL,
    ArriveDays     int            NULL,
    WeeklyRate     decimal(14,3)  NULL,
    UsageChange    decimal(6,2)   NULL,
    Flags          varchar(80)    NOT NULL,          -- comma separated: expedite, overdue, stale, usageup, usagedown, push, ok
    Action         nvarchar(300)  NULL,
    CONSTRAINT PK_OpenOrderLine PRIMARY KEY (RunId, Company, PoNumber, LineNumber)
);

-- Unusual demand events for buyers to answer. Replaces flags.json.
CREATE TABLE calc.DemandFlag (
    RunId          int            NOT NULL REFERENCES calc.Run,
    FlagId         varchar(120)   NOT NULL,          -- item|warehouse|date|customer|order, stable across runs
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    EventDate      date           NOT NULL,
    CustomerNumber varchar(10)    NULL,
    CustomerName   nvarchar(60)   NULL,
    OrderNumber    varchar(10)    NULL,
    Quantity       decimal(14,3)  NOT NULL,
    TypicalOrder   decimal(14,3)  NULL,
    MonthlyUse     decimal(14,3)  NULL,
    Kinds          varchar(60)    NOT NULL,          -- big, new, dsstock, spike, trend
    Why            nvarchar(400)  NULL,
    CONSTRAINT PK_DemandFlag PRIMARY KEY (RunId, FlagId)
);

-- Values the order history suggests A+ should hold. Replaces sugs.json.
CREATE TABLE calc.ProposedAplusUpdate (
    RunId          int            NOT NULL REFERENCES calc.Run,
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    AplusField     varchar(20)    NOT NULL,          -- IBMNOQ today
    FieldLabel     nvarchar(60)   NOT NULL,
    CurrentValue   decimal(14,3)  NULL,
    ProposedValue  decimal(14,3)  NOT NULL,
    Evidence       nvarchar(300)  NULL,
    VendorNumber   varchar(10)    NULL,
    CONSTRAINT PK_ProposedAplusUpdate PRIMARY KEY (RunId, ItemNumber, Warehouse, AplusField)
);
GO

-- The latest published run, which the web app reads by default.
CREATE VIEW calc.CurrentRun AS
SELECT TOP (1) RunId, DataDate, EngineVersion, FinishedAt
FROM calc.Run
WHERE Status = 'published'
ORDER BY DataDate DESC, RunId DESC;
GO
