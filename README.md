# QuickByte SQL Portfolio — Managing a 13-Branch Fast Food Chain

A complete, runnable SQL portfolio project built around a fictional 13-branch
fast food chain, **QuickByte Burger Co.**, operating across Germany. Every
concept below was written as a real query against this schema, tested
end-to-end in PostgreSQL 16, and organized so a recruiter or hiring manager
can trace exactly which SQL skill each file demonstrates.

This project exists to answer one interview question convincingly: **"Show me
you know SQL."**

## Why this project, not just a resume line

Anyone can write "SQL: Advanced" on a CV. This repo instead shows:
- A normalized relational schema designed from scratch (branches, employees,
  menu, orders, inventory, suppliers)
- Every clause and technique in a structured SQL curriculum, applied to a
  believable, non-trivial business problem
- Three "capstone" analytics projects that mirror real Data Analyst / BI
  Developer / Data Engineer interview tasks
- Query plans checked with `EXPLAIN ANALYZE` and indexed accordingly

## The business scenario

QuickByte Burger Co. runs 13 branches across German cities (Berlin, Hamburg,
Munich, Cologne, Frankfurt, Stuttgart, Düsseldorf, Leipzig, Dortmund, Essen,
Bremen, Hannover, Nuremberg). Each branch has its own staff, takes orders
across 4 channels (dine-in, drive-thru, delivery, takeout), sells from a
25-item menu across 7 categories, and tracks its own ingredient inventory
from 5 shared suppliers.

## Entity relationship overview

```
branches ──< employees ──< employee_shifts
   │              │
   │              └──< orders >── customers
   │                     │
   └──< inventory        └──< order_items >── menu_items >── categories
          │
       suppliers
```

- `orders` and `order_items` are the transactional core (1 order → many line items)
- `employees.manager_id` self-references, forming a reporting hierarchy
- `inventory` links each branch to the ingredients it stocks and who supplies them

## How to run this

1. Install PostgreSQL 14+ (or use any Postgres-compatible cloud instance).
2. Create a database: `createdb quickbyte`
3. Run the files **in this order**:
   ```bash
   psql -d quickbyte -f schema/01_schema_ddl.sql
   psql -d quickbyte -f seed/02_seed_data.sql
   psql -d quickbyte -f queries/02_dml_insert_update_delete.sql
   psql -d quickbyte -f queries/03_select_basics.sql
   psql -d quickbyte -f queries/04_filtering.sql
   psql -d quickbyte -f queries/05_joins_and_set_operators.sql
   psql -d quickbyte -f queries/06_row_level_functions.sql
   psql -d quickbyte -f queries/07_aggregate_and_window_functions.sql
   psql -d quickbyte -f queries/08_subqueries_and_cte.sql
   psql -d quickbyte -f queries/09_views_ctas_procs_triggers.sql
   psql -d quickbyte -f queries/10_performance_optimization.sql
   psql -d quickbyte -f projects/11_data_warehousing_project.sql
   psql -d quickbyte -f projects/12_eda_project.sql
   psql -d quickbyte -f projects/13_advanced_analytics_project.sql
   ```
   Every file has been tested end-to-end in this exact sequence with zero errors.
4. Optional: regenerate the seed data yourself with
   `python3 scripts/generate_seed_data.py` (reproducible via a fixed random seed).

> **Dialect note:** written in PostgreSQL. A few topics from the original
> course outline (e.g. `TOP`, `LEN`, `ISNULL`) are SQL Server syntax — each
> is implemented here with its PostgreSQL equivalent (`LIMIT`, `LENGTH`,
> `COALESCE`), with the SQL Server form noted in a comment so both dialects
> are covered.

## Repository structure and topic map

| File | Topics covered |
|---|---|
| `schema/01_schema_ddl.sql` | **DDL**: CREATE (10 tables, constraints, FKs), ALTER (add/rename/retype/drop column, add constraint), DROP (with and without `IF EXISTS`) |
| `seed/02_seed_data.sql` | Realistic sample data: 13 branches, 65 employees, 25 menu items, 40 customers, 5 suppliers, 78 inventory rows, 300 orders, 700+ order lines, 500+ shifts |
| `queries/02_dml_insert_update_delete.sql` | **DML**: INSERT (single row, multi-row, INSERT...SELECT), UPDATE (simple, conditional, UPDATE...FROM), DELETE (with subquery conditions, respecting FK order) |
| `queries/03_select_basics.sql` | **SELECT**: SELECT/FROM/WHERE, ORDER BY, GROUP BY, HAVING, DISTINCT, TOP/LIMIT, query logical execution order |
| `queries/04_filtering.sql` | Comparison operators, AND/OR/NOT, BETWEEN, IN, LIKE/ILIKE |
| `queries/05_joins_and_set_operators.sql` | INNER/LEFT/RIGHT/FULL JOIN, LEFT/RIGHT/FULL anti-joins, CROSS JOIN, choosing the right join, multi-table joins, UNION, UNION ALL, EXCEPT, INTERSECT |
| `queries/06_row_level_functions.sql` | String functions (CONCAT, LOWER/UPPER, TRIM, REPLACE, LENGTH/LEN, LEFT, RIGHT, SUBSTRING), numeric functions (ROUND, ABS), date/time functions, null functions (COALESCE/ISNULL, NULLIF, IS NULL), CASE |
| `queries/07_aggregate_and_window_functions.sql` | COUNT/SUM/AVG/MIN/MAX, window basics, window aggregates, ROW_NUMBER/RANK/DENSE_RANK/NTILE/CUME_DIST/PERCENT_RANK, LAG/LEAD/FIRST_VALUE/LAST_VALUE |
| `queries/08_subqueries_and_cte.sql` | Subquery basics/examples/vs joins, CTE basics, non-recursive & chained CTEs, recursive CTEs (org chart + date spine), CTE vs subqueries |
| `queries/09_views_ctas_procs_triggers.sql` | VIEWS, CTAS, TEMP TABLES, STORED PROCEDURE, FUNCTION, TRIGGERS |
| `queries/10_performance_optimization.sql` | INDEXES (single, composite, partial), PARTITIONS (range partitioning), performance tips (sargable predicates, EXISTS vs IN, UNION ALL) |
| `projects/11_data_warehousing_project.sql` | Star schema build: dimension tables + fact table, BI-style reporting queries |
| `projects/12_eda_project.sql` | Exploratory data analysis: row counts, data quality checks, distributions, outlier detection, dead-stock and inventory-risk checks |
| `projects/13_advanced_analytics_project.sql` | 7 business questions: revenue ranking & contribution, MoM growth, top-N per category, customer LTV tiers, employee productivity, basket analysis, rolling averages |
| `scripts/generate_seed_data.py` | Optional bonus: the Python script that generated the seed data (shows SQL + automation together) |

## AI & SQL (a note on how I used AI tools while building this)

The original curriculum this project maps to includes an "AI & SQL" section —
using AI assistants to generate, explain, and debug SQL, translate between
dialects, and document code. In practice here: I used an AI assistant to draft
and stress-test these scripts, then validated every single file by actually
running it against a live PostgreSQL instance end-to-end before committing —
the discipline of verifying AI-assisted code, not just trusting it, is itself
part of demonstrating SQL competence.

## About me

I'm Madhumitha, an M.Sc. Computer Science graduate (TU Clausthal, 2026)
job-hunting for Data Analyst / Data Engineer / BI Developer roles in Germany.
This repo is part of my application portfolio alongside my resume and cover
letters. Feel free to connect on [GitHub](https://github.com/Madhumithak7).
