---

name: ecto-query

description: Use when creating or refactoring Phoenix contexts, Ecto schemas, queries, filters, policies, changesets, associations, CRUD modules, or database-backed features. Enforces the existing application structure, assoc-based relationships, tenant scoping, explicit queries, input limits, and database constraints.

file_patterns:
- "lib/**/*.ex"
- "lib/**/*_live.ex"
- "lib/**/*_live/*.ex"
- "priv/repo/migrations/*.exs"

## auto_suggest: true

# Phoenix & Ecto Application Conventions

## RULES — Follow these with no exceptions

1. **Always follow the existing application pattern before introducing a new pattern.**
2. **Inspect nearby modules in the same domain before creating new schemas, contexts, filters, policies, queries, components, or CRUD flows.**
3. **Prefer `assoc/2` whenever a relationship already exists in the Ecto schema. Do not manually reproduce association conditions with foreign keys unless there is a concrete reason.**
4. **Prefer explicit `from/2` queries instead of long query pipelines.**
5. **Every multi-tenant query must preserve the application authorization and `company_id` scoping rules.**
6. **Use the domain `Policy` as the source of authorization scope instead of duplicating tenant rules throughout the application.**
7. **Filtering logic belongs in the domain `Filters` module when that pattern already exists for the resource.**
8. **Never create generic query helper functions merely to hide one `where`, `order_by`, `limit`, or `preload`.**
9. **Every user-editable string field in a changeset must have an explicit `validate_length/3`.**
10. **Changeset limits must reflect database/application constraints; never allow effectively unlimited user input without a deliberate reason.**
11. **Back important application invariants with database constraints whenever possible.**
12. **Never convert unrestricted user input to atoms.**
13. **Prefer database filtering, aggregation, ordering, pagination, and existence checks over loading data and processing it with `Enum`.**
14. **Avoid N+1 queries.**
15. **Do not create a new architectural abstraction when an equivalent application pattern already exists.**

---

# 1. Existing Application Conventions Come First

Before implementing a feature, inspect similar features already implemented in the application.

For example, if the project organizes a domain like:

```text
lib/pdv_web/suppliers/
├── filters.ex
├── policy.ex
└── supplier.ex
```

a new equivalent domain should normally follow the same structure.

Example:

```text
lib/pdv_web/customers/
├── filters.ex
├── policy.ex
└── customer.ex
```

Do not arbitrarily introduce:

```text
repositories/
services/
query_builders/
specifications/
commands/
```

if those abstractions are not already part of the application architecture.

Consistency with the existing application is more important than introducing a theoretically preferable abstraction.

---

# 2. Before Creating Code, Inspect Similar Code

When creating a new feature:

1. Find the closest existing domain.
2. Inspect its schema.
3. Inspect its policy.
4. Inspect its filters.
5. Inspect its context or public API.
6. Inspect its LiveView/controller usage.
7. Inspect migrations for database conventions.
8. Reuse the same naming and organization conventions.

For example, when implementing `Customers`, and `Suppliers` already has the desired architecture, use `Suppliers` as the structural reference.

Do not independently redesign the same type of functionality.

---

# 3. Standard Domain Structure

When appropriate for the existing application, resources should follow this organization:

```text
lib/pdv_web/<domain>/
├── filters.ex
├── policy.ex
└── <schema>.ex
```

Responsibilities:

```text
filters.ex
```

Responsible for user-driven filtering and search rules.

```text
policy.ex
```

Responsible for authorization and tenant scope.

```text
<schema>.ex
```

Responsible for:

* schema definition;
* associations;
* changesets;
* normalization;
* field validation;
* database constraints.

Do not move these responsibilities into unrelated modules without an established application precedent.

---

# 4. Prefer `assoc/2` Over Manual Relationship Conditions

When an association exists in the schema, use that association.

Suppose:

```elixir
schema "companies" do
  has_many :suppliers, PdvWeb.Suppliers.Supplier
end
```

and:

```elixir
schema "suppliers" do
  belongs_to :company, PdvWeb.Companies.Company
end
```

When querying suppliers from a company struct, prefer:

```elixir
company
|> assoc(:suppliers)
|> Repo.all()
```

or:

```elixir
Repo.all(
  from(supplier in assoc(company, :suppliers),
    where: supplier.status == :active,
    order_by: [asc: supplier.name]
  )
)
```

Do not manually reconstruct the association:

```elixir
Repo.all(
  from(supplier in Supplier,
    where: supplier.company_id == ^company.id,
    where: supplier.status == :active
  )
)
```

when the parent struct is already available and `assoc/2` correctly represents the intended relationship.

---

# 5. Use Association Joins Instead of Manual Foreign-Key Joins

When a query genuinely requires combining related entities, use the schema association.

## Preferred

```elixir
Repo.all(
  from(product in Product,
    left_join: barcode in assoc(product, :barcodes),
    where: product.company_id == ^company_id,
    where: ilike(barcode.code, ^term),
    distinct: product.id
  )
)
```

## Avoid

```elixir
Repo.all(
  from(product in Product,
    left_join: barcode in ProductBarcode,
    on: barcode.product_id == product.id,
    where: product.company_id == ^company_id,
    where: ilike(barcode.code, ^term),
    distinct: product.id
  )
)
```

The schema already defines the relationship. Do not duplicate that knowledge manually in every query.

This avoids scattering foreign-key implementation details throughout the application.

---

# 6. `assoc/2` Is the Default Relationship Mechanism

Prefer:

```elixir
assoc(product, :barcodes)
```

over manually expressing:

```elixir
barcode.product_id == product.id
```

Prefer:

```elixir
assoc(sale, :items)
```

over:

```elixir
item.sale_id == sale.id
```

Prefer:

```elixir
assoc(company, :suppliers)
```

over manually reconstructing the relationship.

Exceptions are allowed only when the query deliberately does not represent the schema association, such as:

* non-relational matching;
* historical snapshot relationships;
* specialized reporting;
* unusual composite conditions;
* relationships intentionally absent from the schema.

If the association should conceptually exist but does not exist in the schema, first evaluate whether the correct solution is to define it.

---

# 7. Prefer Explicit `from/2`

Queries with meaningful behavior should be readable as one coherent block.

## Preferred

```elixir
sessions =
  Repo.all(
    from(session in CashRegisterSession,
      where: session.company_id == ^company_id,
      where: session.status == :open,
      order_by: [asc: session.opened_at],
      preload: [:opened_by_user]
    )
  )
```

## Avoid

```elixir
sessions =
  CashRegisterSession
  |> where([session], session.company_id == ^company_id)
  |> where([session], session.status == :open)
  |> order_by([session], asc: session.opened_at)
  |> preload([:opened_by_user])
  |> Repo.all()
```

The pipe operator itself is not prohibited.

The rule exists to avoid fragmenting a query into many disconnected transformations.

---

# 8. Do Not Build Queries Through Chains of Tiny Helpers

## Avoid

```elixir
Product
|> by_company(company_id)
|> active()
|> saleable()
|> search(search)
|> ordered()
|> limit_results(limit)
|> Repo.all()
```

Especially avoid helpers such as:

```elixir
defp active(query)
defp by_company(query, company_id)
defp ordered(query)
defp limit_results(query, limit)
```

when they merely wrap one Ecto clause.

Prefer:

```elixir
Repo.all(
  from(product in Product,
    where: product.company_id == ^company_id,
    where: product.status == :active,
    where: product.saleable == true,
    order_by: [asc: product.name],
    limit: ^limit
  )
)
```

The developer reviewing the function should be able to understand the query without navigating through several files and helper functions.

---

# 9. Abstractions Must Represent Domain Concepts

Query helpers are acceptable when they encode a real, reusable domain concept.

Potentially acceptable:

```elixir
def available_for_sale(query, company_id) do
  from(product in query,
    where: product.company_id == ^company_id,
    where: product.status == :active,
    where: product.saleable == true
  )
end
```

but only if `available_for_sale` is genuinely reused and represents an established domain rule.

Do not abstract code merely to reduce line count.

---

# 10. Policy Defines Authorization Scope

Follow the application's policy pattern.

Example:

```elixir
defmodule PdvWeb.Suppliers.Policy do
  import Ecto.Query

  alias PdvWeb.Suppliers.Supplier

  @read_roles [:super_admin, :admin, :seller]
  @write_roles [:super_admin, :admin]

  def scope(:super_admin, _current_user), do: Supplier

  def scope(role, current_user) when role in [:admin, :seller] do
    from supplier in Supplier,
      where: supplier.company_id == ^current_user.company_id
  end

  def can?(operation, role) when operation in [:index, :show],
    do: role in @read_roles

  def can?(operation, role)
      when operation in [:new, :create, :edit, :update, :deactivate, :activate],
      do: role in @write_roles

  def can?(_operation, _role), do: false
end
```

Do not recreate authorization rules independently inside every LiveView or controller.

---

# 11. Scope Before Applying User Filters

When combining authorization and user filtering, authorization scope comes first.

Example:

```elixir
query =
  role
  |> Policy.scope(current_user)
  |> Filters.filter(params)
```

Then execute the query:

```elixir
Repo.all(
  from(supplier in query,
    order_by: [asc: supplier.name]
  )
)
```

A user-controlled filter must never be capable of expanding the authorization scope.

---

# 12. Filters Belong in `Filters`

When the application uses a `Filters` module, keep search/filter construction there.

Example:

```elixir
defmodule PdvWeb.Suppliers.Filters do
  import Ecto.Query, warn: false

  alias PdvWeb.Suppliers.Supplier

  @permitted_filters ~w(search status)

  def filter(query \\ Supplier, params \\ %{}) do
    Enum.reduce(params, query, fn {key, value}, acc ->
      key = to_string(key)

      if key in @permitted_filters and value not in [nil, ""] do
        filter_by(key, value, acc)
      else
        acc
      end
    end)
  end
end
```

Only permitted filters may alter the query.

Do not dynamically apply arbitrary fields sent by the user.

---

# 13. Never Convert Arbitrary Filter Values to Atoms

Avoid:

```elixir
String.to_atom(value)
```

Also avoid depending on:

```elixir
String.to_existing_atom(value)
```

for arbitrary user input.

Even though `String.to_existing_atom/1` does not create atoms, invalid values raise `ArgumentError`.

Prefer explicit mapping:

```elixir
def filter_by("status", "active", query) do
  where(query, [supplier], supplier.status == :active)
end

def filter_by("status", "inactive", query) do
  where(query, [supplier], supplier.status == :inactive)
end

def filter_by("status", _value, query), do: query
```

This is safer and makes accepted values explicit.

---

# 14. Search Terms Must Be Prepared Before the Query

Example:

```elixir
def filter_by("search", value, query) do
  term = "%#{value}%"
  tax_id = String.replace(to_string(value), ~r/\D/, "")

  where(
    query,
    [supplier],
    ilike(supplier.name, ^term) or
      ilike(supplier.trade_name, ^term) or
      supplier.tax_id == ^tax_id
  )
end
```

Keep normalization outside the query expression whenever practical.

---

# 15. Changesets Must Limit Every User-Editable String

Every string that may receive user input must have an explicit maximum size.

Given:

```elixir
field :name, :string
field :trade_name, :string
field :tax_id, :string
field :email, :string
field :phone, :string
field :notes, :string
```

the changeset must contain appropriate limits:

```elixir
|> validate_length(:name, max: 255)
|> validate_length(:trade_name, max: 255)
|> validate_length(:tax_id, max: 14)
|> validate_length(:email, max: 255)
|> validate_length(:phone, max: 30)
|> validate_length(:notes, max: 2_000)
```

Do not leave user-editable strings without bounds.

---

# 16. Limits Are Mandatory Even for Optional Fields

Optional does not mean unlimited.

Bad:

```elixir
field :notes, :string
```

with no size validation.

Good:

```elixir
|> validate_length(:notes, max: 2_000)
```

The same applies to:

* names;
* descriptions;
* notes;
* observations;
* addresses;
* emails;
* phone numbers;
* external identifiers;
* codes;
* titles;
* complements;
* URLs;
* search labels;
* metadata entered by users.

---

# 17. Use Appropriate Limits, Not `255` Automatically Everywhere

The limit must make sense for the field.

Example:

```elixir
|> validate_length(:name, max: 255)
|> validate_length(:email, max: 255)
|> validate_length(:phone, max: 30)
|> validate_length(:zip_code, max: 8)
|> validate_length(:state, max: 2)
|> validate_length(:number, max: 20)
|> validate_length(:complement, max: 255)
|> validate_length(:notes, max: 2_000)
```

Do not use arbitrarily huge limits unless the domain requires them.

---

# 18. Add Minimum Length When the Domain Requires It

Examples:

```elixir
|> validate_length(:name, min: 2, max: 255)
```

or:

```elixir
|> validate_length(:password, min: 8, max: 72)
```

Minimum sizes are domain-dependent.

Maximum sizes are expected for user-controlled strings.

---

# 19. Normalize Before Validating

Prefer:

```elixir
record
|> cast(attrs, [...])
|> update_change(:name, &String.trim/1)
|> update_change(:trade_name, &trim_optional/1)
|> update_change(:tax_id, &normalize_tax_id/1)
|> update_change(:email, &normalize_email/1)
|> validate_required([...])
|> validate_length(...)
|> validate_format(...)
```

Normalization should happen before validations that depend on normalized values.

---

# 20. Optional Blank Strings Should Usually Become `nil`

Use the application helper pattern:

```elixir
defp trim_optional(nil), do: nil

defp trim_optional(value) do
  case String.trim(value) do
    "" -> nil
    trimmed -> trimmed
  end
end
```

This prevents storing meaningless empty strings when the domain considers absence and blank input equivalent.

---

# 21. Normalize Emails

Prefer:

```elixir
defp normalize_email(nil), do: nil

defp normalize_email(value) do
  value
  |> String.trim()
  |> String.downcase()
end
```

Then validate:

```elixir
|> validate_format(
  :email,
  ~r/^[^\s]+@[^\s]+\.[^\s]+$/,
  message: "deve ter um formato válido"
)
|> validate_length(:email, max: 255)
```

---

# 22. Normalize CPF/CNPJ Before Validation

Example:

```elixir
defp normalize_tax_id(nil), do: nil

defp normalize_tax_id(value) do
  String.replace(value, ~r/\D/, "")
end
```

Then validate the normalized representation.

Where the domain requires actual CPF/CNPJ validation, use the validation library already adopted by the application rather than relying solely on digit count.

---

# 23. Changesets Must Preserve `company_id`

If a schema belongs to a company:

```elixir
belongs_to :company, PdvWeb.Companies.Company
```

the creation flow must guarantee that the company is derived from the authenticated context.

Do not trust arbitrary user input to select a tenant.

The application may assign `company_id` before the changeset or through the established context pattern.

The resulting changeset must validate its presence when required:

```elixir
|> validate_required([:company_id, ...])
|> foreign_key_constraint(:company_id)
```

---

# 24. Database Constraints Must Mirror Important Changeset Rules

Application validation improves user feedback.

Database constraints preserve integrity.

Use both where appropriate.

Example:

```elixir
|> unique_constraint([:company_id, :tax_id],
  error_key: :tax_id,
  message: "já está cadastrado nesta empresa"
)
```

with a corresponding database unique index.

For invariants such as valid statuses or bounded normalized identifiers, use appropriate database constraints when the application already follows this pattern.

---

# 25. Changeset Example

```elixir
def changeset(record, attrs) do
  record
  |> cast(attrs, [
    :name,
    :trade_name,
    :tax_id,
    :email,
    :phone,
    :notes,
    :status
  ])
  |> update_change(:name, &String.trim/1)
  |> update_change(:trade_name, &trim_optional/1)
  |> update_change(:tax_id, &normalize_tax_id/1)
  |> update_change(:email, &normalize_email/1)
  |> update_change(:phone, &trim_optional/1)
  |> update_change(:notes, &trim_optional/1)
  |> validate_required([:company_id, :name, :tax_id, :status])
  |> validate_length(:name, min: 2, max: 255)
  |> validate_length(:trade_name, max: 255)
  |> validate_length(:tax_id, max: 14)
  |> validate_format(:tax_id, ~r/^(\d{11}|\d{14})$/,
    message: "deve conter um CPF ou CNPJ válido"
  )
  |> validate_length(:email, max: 255)
  |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/,
    message: "deve ter um formato válido"
  )
  |> validate_length(:phone, max: 30)
  |> validate_length(:notes, max: 2_000)
  |> foreign_key_constraint(:company_id)
  |> unique_constraint([:company_id, :tax_id],
    error_key: :tax_id,
    message: "já está cadastrado nesta empresa"
  )
end
```

---

# 26. Keep Associations in the Schema

If the domain relationship exists, model it.

Example:

```elixir
schema "suppliers" do
  field :name, :string

  belongs_to :company, PdvWeb.Companies.Company

  has_many :stock_movements,
    PdvWeb.Inventory.StockMovement

  timestamps()
end
```

Then queries can rely on:

```elixir
assoc(supplier, :stock_movements)
```

instead of repeating:

```elixir
where: movement.supplier_id == ^supplier.id
```

throughout the codebase.

---

# 27. Query Children Through Associations

Preferred:

```elixir
Repo.all(
  from(movement in assoc(supplier, :stock_movements),
    order_by: [desc: movement.inserted_at]
  )
)
```

Avoid:

```elixir
Repo.all(
  from(movement in StockMovement,
    where: movement.supplier_id == ^supplier.id,
    order_by: [desc: movement.inserted_at]
  )
)
```

when `supplier` is already available.

---

# 28. Preload Using Associations

For straightforward cases:

```elixir
Repo.preload(supplier, :stock_movements)
```

For filtered association preloads:

```elixir
movements_query =
  from(movement in StockMovement,
    where: movement.status == :completed,
    order_by: [desc: movement.inserted_at]
  )

Repo.preload(supplier, stock_movements: movements_query)
```

Do not query each association inside an `Enum.map/2`.

---

# 29. Avoid N+1 Queries

Bad:

```elixir
suppliers
|> Enum.map(fn supplier ->
  Repo.preload(supplier, :stock_movements)
end)
```

Prefer:

```elixir
Repo.preload(suppliers, :stock_movements)
```

or preload as part of the original query when appropriate.

---

# 30. Filters and Aggregations Belong in PostgreSQL

Bad:

```elixir
Supplier
|> Repo.all()
|> Enum.filter(&(&1.status == :active))
|> Enum.sort_by(& &1.name)
```

Good:

```elixir
Repo.all(
  from(supplier in Supplier,
    where: supplier.status == :active,
    order_by: [asc: supplier.name]
  )
)
```

Do not load unnecessary records into the BEAM.

---

# 31. Use `Repo.exists?/1` for Existence Checks

Bad:

```elixir
case Repo.one(query) do
  nil -> false
  _ -> true
end
```

Good:

```elixir
Repo.exists?(
  from(supplier in Supplier,
    where: supplier.company_id == ^company_id,
    where: supplier.tax_id == ^tax_id
  )
)
```

---

# 32. Use `select` When Full Structs Are Not Needed

For reporting:

```elixir
Repo.all(
  from(supplier in Supplier,
    where: supplier.company_id == ^company_id,
    select: %{
      id: supplier.id,
      name: supplier.name,
      tax_id: supplier.tax_id
    }
  )
)
```

Do not load all schema fields when only a few are needed.

---

# 33. Aggregate in the Database

Bad:

```elixir
movements
|> Repo.all()
|> Enum.map(& &1.quantity)
|> Enum.sum()
```

Good:

```elixir
Repo.one(
  from(movement in assoc(supplier, :stock_movements),
    select: coalesce(sum(movement.quantity), 0)
  )
)
```

---

# 34. Pagination Must Happen in the Query

Bad:

```elixir
Supplier
|> Repo.all()
|> Enum.drop(offset)
|> Enum.take(limit)
```

Good:

```elixir
Repo.all(
  from(supplier in query,
    order_by: [asc: supplier.name, asc: supplier.id],
    limit: ^limit,
    offset: ^offset
  )
)
```

If the application uses Flop, follow the existing Flop integration rather than creating another pagination abstraction.

---

# 35. Ordering Should Be Deterministic

For paginated queries:

```elixir
order_by: [
  asc: supplier.name,
  asc: supplier.id
]
```

The unique secondary ordering prevents unstable pages when multiple records have the same primary ordering value.

---

# 36. `fragment/1` Is an Exception

Prefer native Ecto functionality.

Only use `fragment` when the database functionality cannot be reasonably expressed with Ecto.

Never interpolate user-controlled strings into fragments.

Bad:

```elixir
fragment("lower(#{field}) = ?", ^value)
```

Use parameterization and whitelisted fields instead.

---

# 37. Avoid Raw SQL Unless Necessary

Prefer:

```elixir
from(...)
```

over:

```elixir
Ecto.Adapters.SQL.query(...)
```

If raw SQL is required, always parameterize input.

```elixir
Ecto.Adapters.SQL.query(
  Repo,
  "SELECT * FROM suppliers WHERE id = $1",
  [id]
)
```

Never concatenate or interpolate user input into SQL.

---

# 38. Lock Rows for Concurrent Critical Operations

Operations involving:

* inventory;
* stock batches;
* cash registers;
* payment state;
* sequential numbering;
* financial balances;

must consider transaction isolation and row locking.

Example:

```elixir
Repo.transaction(fn ->
  batch =
    Repo.one!(
      from(batch in InventoryBatch,
        where: batch.id == ^batch_id,
        where: batch.company_id == ^company_id,
        lock: "FOR UPDATE"
      )
    )

  # perform mutation using the locked row
end)
```

Do not perform read-modify-write sequences without considering concurrent requests.

---

# 39. Keep Queries Close to Their Domain

Supplier queries belong in the supplier/domain layer.

Product queries belong in the catalog/product domain.

Inventory queries belong in inventory.

Do not create a generic global query layer unless that architecture already exists in the application.

---

# 40. Do Not Duplicate Existing Logic

Before implementing:

```elixir
def normalize_tax_id(...)
```

search whether the application already has an established helper or validation convention.

Before implementing CPF validation, search for the existing CPF validation mechanism.

Before creating pagination, inspect how Flop is already used.

Before implementing authorization, inspect existing policies.

Before creating filters, inspect existing `Filters` modules.

Reuse established behavior instead of creating parallel implementations.

---

# 41. Schema Fields Must Follow Existing Conventions

If the application uses:

```elixir
use PdvWeb.Schema
```

new schemas must use the same base module unless there is a deliberate architectural exception.

If statuses are represented through:

```elixir
field :status, Ecto.Enum,
  values: [active: 0, inactive: 1],
  default: :active
```

equivalent resources should follow that convention.

Do not independently switch to strings, booleans, or integers without a domain reason.

---

# 42. Flop Must Follow the Existing Pattern

When a schema supports Flop:

```elixir
@derive {
  Flop.Schema,
  filterable: [:name, :trade_name, :tax_id, :status],
  sortable: [:name, :trade_name, :tax_id, :status]
}
```

Only expose fields that are intentionally filterable or sortable.

Do not make every field filterable automatically.

Sensitive or internal fields must not be exposed merely for convenience.

---

# 43. Complete Resource Example

```elixir
defmodule PdvWeb.Suppliers.Supplier do
  use PdvWeb.Schema

  @derive {
    Flop.Schema,
    filterable: [:name, :trade_name, :tax_id, :status],
    sortable: [:name, :trade_name, :tax_id, :status]
  }

  schema "suppliers" do
    field :name, :string
    field :trade_name, :string
    field :tax_id, :string
    field :email, :string
    field :phone, :string
    field :notes, :string

    field :status, Ecto.Enum,
      values: [active: 0, inactive: 1],
      default: :active

    belongs_to :company, PdvWeb.Companies.Company

    has_many :stock_movements,
      PdvWeb.Inventory.StockMovement

    timestamps()
  end

  def changeset(record, attrs) do
    record
    |> cast(attrs, [
      :name,
      :trade_name,
      :tax_id,
      :email,
      :phone,
      :notes,
      :status
    ])
    |> update_change(:name, &String.trim/1)
    |> update_change(:trade_name, &trim_optional/1)
    |> update_change(:tax_id, &normalize_tax_id/1)
    |> update_change(:email, &normalize_email/1)
    |> update_change(:phone, &trim_optional/1)
    |> update_change(:notes, &trim_optional/1)
    |> validate_required([:company_id, :name, :tax_id, :status])
    |> validate_length(:name, min: 2, max: 255)
    |> validate_length(:trade_name, max: 255)
    |> validate_length(:tax_id, max: 14)
    |> validate_format(:tax_id, ~r/^(\d{11}|\d{14})$/,
      message: "deve conter um CPF ou CNPJ válido"
    )
    |> validate_length(:email, max: 255)
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+\.[^\s]+$/,
      message: "deve ter um formato válido"
    )
    |> validate_length(:phone, max: 30)
    |> validate_length(:notes, max: 2_000)
    |> foreign_key_constraint(:company_id)
    |> unique_constraint([:company_id, :tax_id],
      error_key: :tax_id,
      message: "já está cadastrado nesta empresa"
    )
  end

  defp normalize_tax_id(nil), do: nil

  defp normalize_tax_id(value) do
    String.replace(value, ~r/\D/, "")
  end

  defp normalize_email(nil), do: nil

  defp normalize_email(value) do
    value
    |> String.trim()
    |> String.downcase()
  end

  defp trim_optional(nil), do: nil

  defp trim_optional(value) do
    case String.trim(value) do
      "" -> nil
      trimmed -> trimmed
    end
  end
end
```

---

# 44. Complete Filters Example

```elixir
defmodule PdvWeb.Suppliers.Filters do
  import Ecto.Query, warn: false

  alias PdvWeb.Suppliers.Supplier

  @permitted_filters ~w(search status)

  def filter(query \\ Supplier, params \\ %{}) do
    Enum.reduce(params, query, fn {key, value}, acc ->
      key = to_string(key)

      if key in @permitted_filters and value not in [nil, ""] do
        filter_by(key, value, acc)
      else
        acc
      end
    end)
  end

  def filter_by("search", value, query) do
    term = "%#{value}%"
    tax_id = String.replace(to_string(value), ~r/\D/, "")

    where(
      query,
      [supplier],
      ilike(supplier.name, ^term) or
        ilike(supplier.trade_name, ^term) or
        supplier.tax_id == ^tax_id
    )
  end

  def filter_by("status", "active", query) do
    where(query, [supplier], supplier.status == :active)
  end

  def filter_by("status", "inactive", query) do
    where(query, [supplier], supplier.status == :inactive)
  end

  def filter_by("status", _value, query), do: query
end
```

---

# 45. Complete Policy Example

```elixir
defmodule PdvWeb.Suppliers.Policy do
  import Ecto.Query

  alias PdvWeb.Suppliers.Supplier

  @read_roles [:super_admin, :admin, :seller]
  @write_roles [:super_admin, :admin]

  def scope(:super_admin, _current_user), do: Supplier

  def scope(role, current_user) when role in [:admin, :seller] do
    from supplier in Supplier,
      where: supplier.company_id == ^current_user.company_id
  end

  def can?(operation, role) when operation in [:index, :show],
    do: role in @read_roles

  def can?(operation, role)
      when operation in [
             :new,
             :create,
             :edit,
             :update,
             :deactivate,
             :activate
           ],
      do: role in @write_roles

  def can?(_operation, _role), do: false
end
```

---

# 46. Checklist Before Creating a New Resource

Before finishing a new domain or CRUD, verify:

* [ ] Did I inspect a similar feature already present in the application?
* [ ] Am I following the same directory and module organization?
* [ ] Is there already a helper or abstraction that solves this problem?
* [ ] Does the schema use the application's base schema module?
* [ ] Are relationships represented with `belongs_to`, `has_many`, or `has_one`?
* [ ] Am I using `assoc/2` instead of manually reconstructing associations?
* [ ] Does authorization live in the `Policy` pattern used by the application?
* [ ] Does filtering live in the `Filters` pattern used by the application?
* [ ] Is tenant scoping applied before user-controlled filters?
* [ ] Are all permitted filters explicitly whitelisted?
* [ ] Did I avoid arbitrary string-to-atom conversion?
* [ ] Does every user-editable string have an explicit maximum length?
* [ ] Are field sizes appropriate for the domain?
* [ ] Are values normalized before validation?
* [ ] Are required fields validated?
* [ ] Are important invariants backed by database constraints?
* [ ] Are uniqueness rules tenant-aware?
* [ ] Did I avoid N+1 queries?
* [ ] Are filtering and aggregation happening in PostgreSQL?
* [ ] Is pagination performed in the database?
* [ ] Is ordering deterministic?
* [ ] Did I avoid unnecessary `fragment/1` and raw SQL?
* [ ] Were concurrent write operations evaluated for transactions/locking?
* [ ] Did I avoid introducing architecture that does not exist elsewhere in the project?

---

# 47. Final Rule

When modifying this application, **do not design each feature in isolation**.

The existing codebase defines the application's conventions.

When a similar implementation already exists, use it as the reference and preserve:

* module organization;
* naming;
* query style;
* policy structure;
* filter structure;
* association usage;
* changeset structure;
* validations;
* database constraints;
* Flop conventions;
* tenant isolation;
* LiveView/context integration.

For relationships, prefer:

```elixir
from(item in assoc(parent, :items),
  where: ...
)
```

and:

```elixir
join: relation in assoc(entity, :relation)
```

when a combined query is necessary.

Do not manually duplicate:

```elixir
relation.parent_id == parent.id
```

when the relationship is already represented by the schema.

For user input, never leave string sizes undefined.

Every user-controlled string must have a deliberate boundary such as:

```elixir
validate_length(:name, max: 255)
```

```elixir
validate_length(:phone, max: 30)
```

```elixir
validate_length(:notes, max: 2_000)
```

The expected priorities are, in order:

1. application consistency;
2. authorization and tenant isolation;
3. data integrity;
4. explicit and readable code;
5. correct use of Ecto associations;
6. bounded and validated user input;
7. database efficiency;
8. maintainability.

Do not sacrifice these properties merely to reduce the number of lines of code.
