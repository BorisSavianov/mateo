create table record (          -- the original of everything that syncs
  name   text primary key,     -- game-…, day-…, settings
  kind   integer not null,     -- 1 game, 2 day, 3 settings
  body   blob,                 -- the record; null if only a newer version is held
  unsent integer not null,     -- 1 while iCloud doesn't have this version
  edit   integer not null,     -- goes up with every change
  gone   real,                 -- when this device first saw the game's present deletion, or null; never sent
  apple  blob,                 -- Apple's part of the iCloud record, kept only while needed
  held   blob                  -- a newer version that this app can't read yet
);
create index record_unsent on record(kind) where unsent = 1;
create index record_gone on record(gone) where gone is not null;

create table state (           -- this device only
  key    text primary key,     -- device, stamp, account, sync, derived, link, and section 5's local settings
  value  blob
);

create table library (         -- worked out from the game records, without emptied ones
  id text primary key, of text, kind integer, begun text, played real, ended real, finished integer,
  deleted real, result integer, how integer, white text, black text, you integer,
  setting integer, style text, label integer, counted integer, moves integer, opening text,
  accuracyWhite real, accuracyBlack real, graph blob
);
create index library_list on library(finished, begun desc) where deleted is null;
create index library_counted on library(ended) where counted = 1 and deleted is null;

create table own (             -- worked out from the reviews: puzzles from your own games
  id text primary key, game text, at integer, win integer, fen text, moves text, begun text
);
create index own_game on own(game);

create table entry (           -- worked out from the day records
  id text primary key, kind integer, at real, device text, day text,
  puzzle text, rating integer, deviation integer, solved integer, wrong text, ms integer, how integer
);
create index entry_puzzle on entry(puzzle, at) where kind = 1;
create index entry_at on entry(kind, at, device);

create virtual table search using fts5(id unindexed, words);
