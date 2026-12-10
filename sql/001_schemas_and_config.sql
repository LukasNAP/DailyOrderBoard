-- Daily Order Board: schemas and settings.
-- Target: Azure SQL Database. Run in order: 001, 002, 003, 004.
--
-- staging  raw nightly copies from DWStage (designed once the DWStage tables are mapped)
-- config   settings purchasing can change without a code change
-- calc     what the nightly engine produced, one set of rows per run
-- app      what buyers entered on the board
-- queue    work sent to irest, and work left for a person to do in A+

CREATE SCHEMA staging;
GO
CREATE SCHEMA config;
GO
CREATE SCHEMA calc;
GO
CREATE SCHEMA app;
GO
CREATE SCHEMA queue;
GO

-- One row per demand pattern and rank, for example SmoothA.
-- Values from Stewart's deck, Reorder_Formula_Explained_2026-12-07, slide 8.
CREATE TABLE config.PatternRule (
    PatternClass        varchar(20)   NOT NULL PRIMARY KEY,
    ReviewWeeks         tinyint       NOT NULL,   -- 1, 2 or 4
    PlaybookStopDays    decimal(6,2)  NOT NULL,   -- Charlotte Reorder Playbook days
    StopShare           decimal(4,3)  NOT NULL,   -- share of the playbook days used, 0.85 today
    Method              varchar(10)   NOT NULL,   -- formula (Smooth) or simulation (the rest)
    ServiceLevel        decimal(4,3)  NOT NULL,   -- 0.95 = 95% chance of not running out in a cycle
    SimulationTrials    smallint      NOT NULL DEFAULT 600,
    FixedOrderWeeks     decimal(4,1)  NULL,       -- NULL = take from lead time
    MinOrderWeeks       decimal(4,1)  NOT NULL DEFAULT 3,
    MaxOrderWeeks       decimal(4,1)  NOT NULL DEFAULT 4,
    IsStocked           bit           NOT NULL DEFAULT 1,
    ChangedBy           nvarchar(128) NOT NULL DEFAULT SUSER_SNAME(),
    ChangedAt           datetime2(0)  NOT NULL DEFAULT SYSUTCDATETIME()
);

INSERT config.PatternRule (PatternClass, ReviewWeeks, PlaybookStopDays, StopShare, Method, ServiceLevel, FixedOrderWeeks, MinOrderWeeks, MaxOrderWeeks) VALUES
 ('SmoothA',       1, 60, 0.85, 'formula',    0.95, NULL, 3, 4),
 ('SmoothB',       1, 60, 0.85, 'formula',    0.95, NULL, 3, 4),
 ('SmoothC',       2, 90, 0.85, 'formula',    0.95, NULL, 3, 8),
 ('ErraticA',      1, 90, 0.85, 'simulation', 0.95, NULL, 3, 4),
 ('ErraticB',      1, 90, 0.85, 'simulation', 0.95, NULL, 3, 4),
 ('ErraticC',      2, 75, 0.85, 'simulation', 0.95, NULL, 3, 8),
 ('IntermittentA', 1, 90, 0.85, 'simulation', 0.95, NULL, 3, 4),
 ('IntermittentB', 2, 60, 0.85, 'simulation', 0.90, 3,    3, 3),
 ('IntermittentC', 4, 45, 0.85, 'simulation', 0.80, 2,    2, 2),
 ('LumpyA',        4, 45, 0.85, 'simulation', 0.85, 2,    2, 2),
 ('LumpyB',        4, 30, 0.85, 'simulation', 0.80, 2,    2, 2);

-- Every change to a pattern rule, so a surprising suggestion can be traced to a setting.
CREATE TABLE config.PatternRuleHistory (
    HistoryId     bigint IDENTITY PRIMARY KEY,
    PatternClass  varchar(20)   NOT NULL,
    Before        nvarchar(max) NOT NULL,   -- JSON of the old row
    After         nvarchar(max) NOT NULL,   -- JSON of the new row
    ChangedBy     nvarchar(128) NOT NULL,
    ChangedAt     datetime2(0)  NOT NULL DEFAULT SYSUTCDATETIME()
);

-- Single values the engine and the app read.
CREATE TABLE config.Setting (
    Name       varchar(60)    NOT NULL PRIMARY KEY,
    Value      nvarchar(400)  NOT NULL,
    Note       nvarchar(400)  NULL,
    ChangedBy  nvarchar(128)  NOT NULL DEFAULT SUSER_SNAME(),
    ChangedAt  datetime2(0)   NOT NULL DEFAULT SYSUTCDATETIME()
);

INSERT config.Setting (Name, Value, Note) VALUES
 ('DemandHalfLifeWeeks',      '26',         'Older weeks count half as much every this many weeks'),
 ('WeekCapTimesMedian',       '5',          'A week above this many times the median selling week is capped'),
 ('LeadItemWeightConstant',   '4',          'Item lead time weight is n / (n + this), against the vendor''s'),
 ('LeadDefaultDays',          '30',         'Lead time when there are fewer than 3 receipts'),
 ('LeadDefaultSpreadDays',    '10',         'Lead time spread when there are fewer than 3 receipts'),
 ('LeadCapDays',              '150',        'Receipts longer than this are capped'),
 ('PatternHistoryWeeks',      '52',         'Weeks of sales used to classify the pattern'),
 ('NewItemWeeks',             '26',         'Fewer weeks of sales than this makes an item New'),
 ('SubtractCommitted',        '0',          '1 = take allocated and backordered out of the position (recommended, waiting on Stewart)'),
 ('FlagMinimumValue',         '1000',       'Smallest flagged event worth showing, in dollars'),
 ('FlagWindowWeeks',          '26',         'How far back flags look'),
 ('ReviewCycleStartMonday',   '2023-11-20', 'Two- and four-week review cycles count Mondays from this date'),
 ('StaleLateDaysNothingIn',   '90',         'Open line this late with nothing received is stale'),
 ('StaleLateDaysAny',         '180',        'Open line this late is stale whatever was received'),
 ('UsageChangeRatio',         '1.4',        'Last 8 weeks against the earlier 18 weeks that counts as usage up or down'),
 ('IrestMaxWritesPerMinute',  '6',          'Pace of purchase order creates sent to irest (to agree with Lynn)');
GO
