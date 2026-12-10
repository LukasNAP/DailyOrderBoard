-- Work leaving the board for A+.
--
-- PurchaseOrderRequest: creates and approvals sent to irest by the write worker.
-- ManualTask: work irest cannot do yet, for a person to do in A+
--   (cancel a line, set minimum order quantity), and the export file
--   that replaces the board's "A+ entry file" until irest is connected.

CREATE TABLE queue.PurchaseOrderRequest (
    RequestId       bigint IDENTITY PRIMARY KEY,
    IdempotencyKey  uniqueidentifier NOT NULL DEFAULT NEWID() UNIQUE,  -- sent to irest; a retry can never make a second order
    Company         varchar(3)     NOT NULL,
    VendorNumber    varchar(10)    NOT NULL,
    Warehouse       varchar(4)     NOT NULL,
    BuyerCode       varchar(10)    NOT NULL,
    RequestedBy     nvarchar(128)  NOT NULL,    -- the signed-in buyer
    AplusUserId     varchar(10)    NOT NULL,    -- sent to irest as X-User-Id
    Body            nvarchar(max)  NOT NULL,    -- the irest create body, JSON
    State           varchar(12)    NOT NULL DEFAULT 'queued'
                    CHECK (State IN ('queued','rehearsing','refused','creating','created','approving','approved','failed','cancelled')),
    Attempts        tinyint        NOT NULL DEFAULT 0,
    PoNumber        varchar(10)    NULL,        -- assigned by A+, returned by irest
    Warnings        nvarchar(max)  NULL,        -- warnings A+ raised and irest listed
    LastStatus      smallint       NULL,        -- last HTTP status from irest
    LastMessage     nvarchar(2000) NULL,        -- A+'s own message, as irest returned it
    CreatedAt       datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    UpdatedAt       datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);
CREATE INDEX IX_PurchaseOrderRequest_State ON queue.PurchaseOrderRequest (State, CreatedAt);

-- Which buyer actions each request carries, so the nightly comparison can match them.
CREATE TABLE queue.PurchaseOrderRequestLine (
    RequestId       bigint         NOT NULL REFERENCES queue.PurchaseOrderRequest,
    LineSeq         smallint       NOT NULL,
    ActionId        bigint         NOT NULL REFERENCES app.SuggestionAction,
    ItemNumber      varchar(30)    NOT NULL,
    Quantity        decimal(14,3)  NOT NULL,
    UnitCost        decimal(14,4)  NULL,
    NeedBy          date           NULL,        -- kept for the buyer; irest cannot send it to A+ yet
    CONSTRAINT PK_PurchaseOrderRequestLine PRIMARY KEY (RequestId, LineSeq)
);

-- Every call to irest, request and answer, for audit and support.
CREATE TABLE queue.IrestCall (
    CallId          bigint IDENTITY PRIMARY KEY,
    RequestId       bigint         NULL REFERENCES queue.PurchaseOrderRequest,
    Method          varchar(6)     NOT NULL,
    Path            varchar(200)   NOT NULL,
    Preflight       bit            NOT NULL DEFAULT 0,
    Status          smallint       NULL,
    DurationMs      int            NULL,
    RequestBody     nvarchar(max)  NULL,
    ResponseBody    nvarchar(max)  NULL,
    CalledAt        datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

-- Work for a person in A+, because irest cannot do it yet.
CREATE TABLE queue.ManualTask (
    TaskId          bigint IDENTITY PRIMARY KEY,
    Kind            varchar(20)    NOT NULL
                    CHECK (Kind IN ('cancel_line','set_minimum_qty','enter_po_line')),
    Company         varchar(3)     NULL,
    PoNumber        varchar(10)    NULL,
    LineNumber      varchar(5)     NULL,
    ItemNumber      varchar(30)    NULL,
    Warehouse       varchar(4)     NULL,
    VendorNumber    varchar(10)    NULL,
    Detail          nvarchar(max)  NOT NULL,    -- JSON: what to enter, open quantity and value, proposed value
    RequestedBy     nvarchar(128)  NOT NULL,
    RequestedAt     datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME(),
    ExportedAt      datetime2(0)   NULL,        -- included in a downloaded A+ entry file
    DoneBy          nvarchar(128)  NULL,
    DoneAt          datetime2(0)   NULL,
    VerifiedRunId   int            NULL         -- the nightly run that saw the change in A+
);
CREATE INDEX IX_ManualTask_Open ON queue.ManualTask (Kind, DoneAt) WHERE DoneAt IS NULL;
GO
