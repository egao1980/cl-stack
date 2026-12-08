# Cookbook: SQL (connectivity / Core / ORM / migrate)

**Audience:** people who know SQLAlchemy (Engine / Core / ORM) and Alembic, or JDBC and a query builder, and want the same in the Lisp stack.

**Packages:**

| Layer | Python / Java | Lisp |
|-------|---------------|------|
| Connectivity | Engine / DB-API / JDBC | [`sql-protocol`](https://github.com/egao1980/sql-protocol) (`stack-sql`) + `sql-backend-*` |
| Query DSL | SQLAlchemy Core / jOOQ | [`sql-query`](https://github.com/egao1980/sql-query) (`stack-sql-query`) + dialect backends |
| ORM | SQLAlchemy ORM | [`sql-orm`](https://github.com/egao1980/sql-orm) (`stack-sql-orm`). This is **not** Mito |
| Migrations | Alembic | [`sql-migrate`](https://github.com/egao1980/sql-migrate) (`stack-sql-migrate`). It versions sql-orm ops |

The capability brief is [sql.md](../capabilities/sql.md).

```lisp
(cl-repo:load-system "sql-backend-sqlite3" :version "0.1.0")
(cl-repo:load-system "sql-query-sqlite3" :version "0.2.0")   ; pulls sql-query
(cl-repo:load-system "sql-orm" :version "0.1.0")             ; pulls sql-protocol + sql-query
(cl-repo:load-system "sql-migrate" :version "0.1.0")         ; revision runner (needs a sqlite/pg backend to apply)
```

For Postgres, load `sql-backend-postgres` and `sql-query-postgres`. They can replace the sqlite3 pair or sit beside it.

---

## 1. Connectivity (`sql-protocol`)

This layer takes raw SQL strings and parameters. It has no DSL.

```lisp
(asdf:load-system "sql-backend-sqlite3")

(stack-sql:with-connection (c :driver :sqlite3 :database-name ":memory:")
  (stack-sql:execute c "CREATE TABLE t (id INTEGER PRIMARY KEY, name TEXT)")
  (stack-sql:execute c "INSERT INTO t (name) VALUES (?)" '("ada"))
  (stack-sql:fetch-all (stack-sql:execute c "SELECT * FROM t")))
;; ⇒ ((:ID 1 :NAME "ada"))

(stack-sql:with-transaction (c)
  (stack-sql:execute c "INSERT INTO t (name) VALUES (?)" '("grace")))

(let ((pool (stack-sql:make-pool stack-sql:*sql-backend*
                                 :database-name ":memory:"
                                 :max 4)))
  (stack-sql:with-pool-connection (c pool)
    (stack-sql:ping c)))
```

Postgres:

```lisp
(asdf:load-system "sql-backend-postgres")
(stack-sql:connect :driver :postgres
                   :database-name "app"
                   :username "app"
                   :password "secret")
```

| Want | Call |
|------|------|
| one-shot connect | `with-connection` / `connect` |
| txn | `with-transaction` |
| pool | `make-pool` + `with-pool-connection` |
| escape hatch | `raw-connection` returns the underlying cl-dbi connection |

---

## 2. Core DSL (`sql-query`)

A CLOS AST compiles to a SQL string and parameters. Filters and DDL are objects. You do not concatenate strings.

```lisp
(asdf:load-system "sql-query-sqlite3")
(asdf:load-system "sql-backend-sqlite3")

(use-package :sql-query)

(multiple-value-bind (sql params)
    (compile-sql
     (select (columns :id (label (count :*) :n))
             (from :users)
             (where (sql-and (:= :active 1)
                             (sql-fragment "created_at > ?" "2020-01-01")))
             (order-by :name)
             (limit 10))
     :dialect (sql-query-sqlite3:make-sqlite3-dialect))
  (list sql params))
```

You can execute a query through the protocol. When the backends are loaded, `dialect-for-connection` picks the dialect automatically:

```lisp
(stack-sql:with-connection (c :driver :sqlite3 :database-name ":memory:")
  (sql-query:execute-query
   c
   (create-table :users
     (column :id :type :integer :primary-key t :autoincrement t)
     (column :name :type :text :not-null t)))
  (sql-query:execute-query
   c
   (insert-into :users (columns :name) (sql-values "ada")))
  (sql-query:fetch-all-query
   c
   (select (columns :id :name) (from :users) (where (:= :name "ada")))))
```

| Want | Call |
|------|------|
| DML | `select` / `insert-into` / `update` / `delete-from` |
| DDL | `create-table` / `alter-table` / `drop-table` / … |
| raw nestable SQL | `sql-fragment` |
| compile only | `compile-sql` |
| run on connection | `execute-query` / `fetch-query` / `fetch-all-query` |
| vendor bits | dialect backends and the open `sql-extension` hooks |

---

## 3. ORM (`sql-orm`)

This layer has `defmodel`, the persistence generic functions, and schema snapshot and diff. Filters are **sql-query** expressions.

```lisp
(asdf:load-system "sql-backend-sqlite3")
(asdf:load-system "sql-query-sqlite3")
(asdf:load-system "sql-orm")

(defmodel user ()
  (id :integer :primary-key t :autoincrement t)
  (name :text :not-null t)
  (email :text)
  (:table users)
  (:has-many posts post :key user-id)
  (:compute label (self)
    (format nil "~A <~A>" (name self) (email self))))

(with-orm-connection (c :driver :sqlite3 :database-name ":memory:")
  (ensure-schema c 'user)
  (let ((u (persist (make-instance 'user :name "ada" :email "a@x"))))
    (label u)                       ; ⇒ "ada <a@x>"
    (find-instance 'user (id u))
    (select-instances 'user :where (:= :name "ada"))
    (destroy u)))
```

### Schema ops (reversible algebra)

```lisp
(let* ((old (schema-snapshot 'user))
       ;; … redefine model / build a new snapshot …
       (new (schema-snapshot 'user))
       (mig (make-migration old new :name "add-email" :revision "0002")))
  (upgrade-schema c mig)
  (downgrade-schema c mig))
```

`sql-orm` owns the algebra of schema operations. To version a chain of them and apply it, use `sql-migrate`:

```lisp
(asdf:load-system "sql-migrate")
(let ((dir (stack-sql-migrate:make-script-directory)))
  (stack-sql-migrate:make-revision dir nil snap-v1 :id "0001" :name "widgets")
  (stack-sql-migrate:make-revision dir snap-v1 snap-v2 :id "0002" :name "add-color")
  (stack-sql-migrate:upgrade c dir)              ; → head
  (stack-sql-migrate:current-revision c dir)     ; "0002"
  (stack-sql-migrate:downgrade c dir :count 1))  ; → "0001"
```

History is linear in 0.1.0, and a fork signals `branch-not-supported`. The version table is `sql_migrate_version`. A `versions/` file layout comes later.

| Want | Call |
|------|------|
| define model | `defmodel` (`:table` / `:has-many` / `:belongs-to` / `:compute`) |
| CRUD | `persist` / `destroy` / `refresh` / `find-instance` / `select-instances` |
| create tables from models | `ensure-schema` |
| structural diff | `schema-snapshot` / `diff-schema` give a `schema-op` list |
| apply / roll back one migration | `upgrade-schema` / `downgrade-schema` |
| version + walk a chain | `sql-migrate` `upgrade` / `downgrade` / `stamp` |

There is no identity map and no Mito façade. `sql-migrate` versions sql-orm ops. It does not invent a second DDL algebra.

---

## Layer pick

| You need… | Use |
|-----------|-----|
| execute SQL strings | `sql-protocol` only |
| composable queries / DDL AST | + `sql-query` (+ dialect) |
| models / DAO / schema diff | + `sql-orm` |
| Alembic-style revisions | + `sql-migrate` |

Applications pick the highest layer they need. Libraries that only execute SQL should depend on **`sql-protocol`**.
