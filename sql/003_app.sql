-- What buyers entered on the board. Replaces the artifact's shared database
-- collections, named in brackets. Every row carries who and when, taken from
-- the Entra ID sign-in.

-- What the buyer did with a suggestion (feedback).
CREATE TABLE app.SuggestionAction (
    ActionId       bigint IDENTITY PRIMARY KEY,
    BoardDate      date           NOT NULL,
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    SuggestedQty   decimal(14,3)  NOT NULL,
    Action         varchar(10)    NOT NULL CHECK (Action IN ('ordered','changed','skipped','earlier')),
    Quantity       decimal(14,3)  NULL,
    Reason         nvarchar(60)   NULL,
    Note           nvarchar(200)  NULL,
    -- snapshot so the A+ entry file and the purchase order create need no join back to a run
    VendorNumber   varchar(10)    NULL,
    VendorName     nvarchar(60)   NULL,
    UnitOfMeasure  varchar(4)     NULL,
    UnitCost       decimal(14,4)  NULL,
    LeadDays       decimal(7,2)   NULL,
    EnteredBy      nvarchar(128)  NOT NULL,
    EnteredAt      datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_SuggestionAction UNIQUE (BoardDate, ItemNumber, Warehouse)
);

-- A buyer's answer to a flagged demand event (anomalyAnswers).
CREATE TABLE app.FlagAnswer (
    FlagId         varchar(120)   NOT NULL PRIMARY KEY,
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    CustomerNumber varchar(10)    NULL,
    Answer         varchar(10)    NOT NULL CHECK (Answer IN ('onetime','repeat','newcust','dsstock')),
    ExpectedMonthly decimal(14,3) NULL,
    AnsweredBy     nvarchar(128)  NOT NULL,
    AnsweredAt     datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

-- A rule for every item a customer buys (customerRules).
CREATE TABLE app.CustomerRule (
    CustomerNumber varchar(10)    NOT NULL PRIMARY KEY,
    CustomerName   nvarchar(60)   NULL,
    RuleType       varchar(10)    NOT NULL CHECK (RuleType IN ('dropship','stock')),
    SetBy          nvarchar(128)  NOT NULL,
    SetAt          datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

-- An order multiple or minimum the team set, all warehouses (orderMult).
CREATE TABLE app.OrderMultiple (
    ItemNumber     varchar(30)    NOT NULL PRIMARY KEY,
    Multiple       int            NOT NULL DEFAULT 0,   -- 0 = use the estimate
    MinimumQty     decimal(14,3)  NOT NULL DEFAULT 0,
    SetBy          nvarchar(128)  NOT NULL,
    SetAt          datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

-- A pattern a buyer chose over the calculated one (groundwork seen in the board on December 10).
CREATE TABLE app.PatternOverride (
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    PatternClass   varchar(20)    NOT NULL REFERENCES config.PatternRule,
    Reason         nvarchar(200)  NULL,
    SetBy          nvarchar(128)  NOT NULL,
    SetAt          datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_PatternOverride PRIMARY KEY (ItemNumber, Warehouse)
);

-- How often to check a vendor's open orders (vendorPrefs).
CREATE TABLE app.VendorCheckSetting (
    VendorNumber   varchar(10)    NOT NULL PRIMARY KEY,
    VendorName     nvarchar(60)   NULL,
    CheckEveryDays smallint       NOT NULL DEFAULT 0,   -- 0 = never
    CheckOnExpedite bit           NOT NULL DEFAULT 0,
    Email          nvarchar(254)  NULL,
    LastCheckedAt  datetime2(0)   NULL,
    LastCheckKind  varchar(10)    NULL,                 -- drafted, marked
    SetBy          nvarchar(128)  NOT NULL,
    SetAt          datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

-- Each vendor check, and the lines it covered (vendorChecks).
CREATE TABLE app.VendorCheck (
    CheckId        bigint IDENTITY PRIMARY KEY,
    VendorNumber   varchar(10)    NOT NULL,
    Kind           varchar(10)    NOT NULL,             -- drafted, marked
    Lines          nvarchar(max)  NOT NULL,             -- JSON list of PO-line keys
    CheckedBy      nvarchar(128)  NOT NULL,
    CheckedAt      datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

-- A per-line override of the vendor's check interval (orderPrefs).
CREATE TABLE app.OrderLineCheckSetting (
    Company        varchar(3)     NOT NULL,
    PoNumber       varchar(10)    NOT NULL,
    LineNumber     varchar(5)     NOT NULL,
    Mode           varchar(8)     NOT NULL CHECK (Mode IN ('inherit','7','14','30','exp','never')),
    SetBy          nvarchar(128)  NOT NULL,
    SetAt          datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_OrderLineCheckSetting PRIMARY KEY (Company, PoNumber, LineNumber)
);

-- A buyer's decision on a proposed A+ update (fieldReview).
CREATE TABLE app.AplusUpdateDecision (
    ItemNumber     varchar(30)    NOT NULL,
    Warehouse      varchar(4)     NOT NULL,
    AplusField     varchar(20)    NOT NULL,
    CurrentValue   decimal(14,3)  NULL,
    ProposedValue  decimal(14,3)  NOT NULL,
    Decision       varchar(10)    NOT NULL CHECK (Decision IN ('confirmed','changed','rejected')),
    ChosenValue    decimal(14,3)  NULL,
    DecidedBy      nvarchar(128)  NOT NULL,
    DecidedAt      datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    CONSTRAINT PK_AplusUpdateDecision PRIMARY KEY (ItemNumber, Warehouse, AplusField)
);
GO
