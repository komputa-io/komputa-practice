# Data access

- **SQLAlchemy 2.0.** Use the typed ORM (`Mapped[...]`, `mapped_column`) for a
  relational domain, and Core (`select`, `insert`) for a query-shaped store.
- **Keep entities with domain rules as frozen dataclasses in a `domain` package
  that imports no I/O** (no `sqlalchemy`, `httpx`, `fastapi`). The ORM classes
  live in the data-access package and map to and from them, the same way
  pydantic stays at a wire boundary. The use cases and the data access both
  import `domain`; `domain` imports neither.
- **Skip the dual-model ceremony for simple CRUD tables.** Where a table has no
  domain rules or invariants to isolate, a slice may use its SQLAlchemy 2.0
  `Mapped[...]` model directly and project read queries with `select(...)`
  (aligning with `house-architecture`: CRUD needs no domain ceremony).
- **An import contract holds `domain` pure.** Add `import-linter` to the dev
  group and a `.importlinter` with a `forbidden` contract from `<package>.domain`
  to the data-access package and I/O libraries
  (`include_external_packages = True`). The full gate runs `lint-imports` when
  `.importlinter` exists.
- **Plain `sqlite3` for a few small tables** with no relations worth mapping.
- **Not the Django ORM outside Django, and not SQLModel.**
- **Do not migrate an existing app to these choices** just to follow the rule.

## Slices and stores

- **With the ORM, the handler uses the session directly.** Without it, each
  slice has one store module (`store.py`) that holds queries, not rules.
- **A query slice selects the columns it returns.** It does not load ORM objects
  to map them.

## Tenant and user isolation

```python
# Good (illustrative): resolve owner_id BEFORE the lambda and set include_aliases=True.
# Never call current_owner() inside the lambda: SQLAlchemy caches lambda SQL per class,
# so a function call inside the lambda bakes the first tenant's ID into the cache.
@event.listens_for(Session, "do_orm_execute")
def _apply_tenant_filter(execute_state: ORMExecuteState) -> None:
    if (
        execute_state.is_select
        and not execute_state.is_column_load
        and not execute_state.is_relationship_load
        and not execute_state.execution_options.get("include_all_tenants", False)
    ):
        owner_id = current_owner()  # raises when unset
        execute_state.statement = execute_state.statement.options(
            with_loader_criteria(
                TenantOwned,
                lambda cls: cls.owner_id == owner_id,
                include_aliases=True,
                track_closure_variables=True,
            )
        )
```

- **One global filter on the session**: a `do_orm_execute` event that resolves
  `owner_id = current_owner()` *before* building the lambda and applies
  `with_loader_criteria(TenantOwned, lambda cls: cls.owner_id == owner_id, include_aliases=True)`.
  `include_aliases=True` covers aliased joins and self-joins; capturing the
  scalar `owner_id` in the closure lets SQLAlchemy safely bind it per execution
  under `track_closure_variables=True` (default). Never call `current_owner()`
  inside the lambda—SQLAlchemy caches lambda expressions, so an internal getter
  call leaks the first tenant's value across executions. If a dynamic predicate
  cannot bind a plain closure scalar, pass an explicit `bindparam` or disable
  closure tracking with `track_closure_variables=False`. Without the ORM, store
  functions take a required `owner_id` argument.
- **A bypass lifts only the filter it names**, through one named, reviewed
  function (e.g. setting the single `include_all_tenants=True` execution
  option).
- **`text()` and Core statements skip the filter**, so they take `owner_id` as a
  required argument. The database holds the final boundary (`house-architecture`).
- **Test it**: user A cannot see, change or delete user B's rows, including over
  aliased joins and consecutive requests for different tenants on the same
  engine.

## Writes

- **Make every write safe to repeat**: an upsert on a natural key
  (`insert ... on conflict do update`), or a guard that returns an
  `AlreadyExists` case.
- **Timestamps come from an injected clock**, not a database default, so tests
  control them.
