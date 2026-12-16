-- 001_foundation.sql
-- People (departments, employees), transactional number sequences and lookup tables.
-- Reversible by 001_foundation_down.sql. Depends on nothing.

-- Departments: referenced by employees. RESTRICT on delete so a department cannot
-- vanish while people still point to it.
CREATE TABLE departments (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name VARCHAR(80) NOT NULL,
  location VARCHAR(80) NOT NULL,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_departments_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Company departments; name is the natural key';

-- Employees are never hard-deleted (orders refer to sales reps); is_active marks leavers.
-- manager_id is a self-FK: SET NULL keeps the hierarchy valid if a manager row is removed.
CREATE TABLE employees (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  employee_code VARCHAR(12) NOT NULL,
  first_name VARCHAR(60) NOT NULL,
  last_name VARCHAR(60) NOT NULL,
  email VARCHAR(150) NOT NULL,
  department_id BIGINT UNSIGNED NOT NULL,
  manager_id BIGINT UNSIGNED NULL,
  job_title VARCHAR(80) NOT NULL,
  hire_date DATE NOT NULL,
  termination_date DATE NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_employees_employee_code (employee_code),
  UNIQUE KEY uq_employees_email (email),
  KEY idx_employees_department_id (department_id),
  KEY idx_employees_manager_id (manager_id),
  CONSTRAINT fk_employees_department FOREIGN KEY (department_id)
    REFERENCES departments (id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CONSTRAINT fk_employees_manager FOREIGN KEY (manager_id)
    REFERENCES employees (id) ON DELETE SET NULL ON UPDATE RESTRICT,
  CONSTRAINT chk_employees_is_active CHECK (is_active IN (0, 1)),
  CONSTRAINT chk_employees_termination_date CHECK (termination_date IS NULL OR termination_date >= hire_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Staff records with self-referencing manager hierarchy';

-- Order numbers must be unique under concurrency. A one-row counter locked with
-- SELECT ... FOR UPDATE is simple and safe without relying on table auto_increment gaps.
CREATE TABLE code_sequences (
  name VARCHAR(40) NOT NULL,
  next_value INT UNSIGNED NOT NULL,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (name),
  CONSTRAINT chk_code_sequences_next_value CHECK (next_value > 0)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Named counters for human-readable document numbers';

-- Lookup tables instead of ENUM: adding a status is an INSERT, not a schema change.
CREATE TABLE order_statuses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(20) NOT NULL,
  label VARCHAR(40) NOT NULL,
  description VARCHAR(200) NULL,
  sort_order SMALLINT UNSIGNED NOT NULL DEFAULT 100,
  PRIMARY KEY (id),
  UNIQUE KEY uq_order_statuses_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Allowed order lifecycle states (pending, confirmed, shipped, completed, cancelled)';

CREATE TABLE payment_statuses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(20) NOT NULL,
  label VARCHAR(40) NOT NULL,
  description VARCHAR(200) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_payment_statuses_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Allowed payment states';

CREATE TABLE payment_methods (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code VARCHAR(20) NOT NULL,
  label VARCHAR(40) NOT NULL,
  description VARCHAR(200) NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_payment_methods_code (code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Allowed payment methods';

-- Reference rows. Explicit ids keep fresh installs identical to the seed's expectations.
INSERT INTO order_statuses (id, code, label, description, sort_order) VALUES
  (1, 'pending',   'Pending',   'Order recorded, stock not yet confirmed', 10),
  (2, 'confirmed', 'Confirmed', 'Stock reserved and order accepted', 20),
  (3, 'shipped',   'Shipped',   'Order left the warehouse', 30),
  (4, 'completed', 'Completed', 'Delivered and closed', 40),
  (5, 'cancelled', 'Cancelled', 'Order cancelled and stock restored', 50)
AS new ON DUPLICATE KEY UPDATE label = new.label, description = new.description, sort_order = new.sort_order;

INSERT INTO payment_statuses (id, code, label, description) VALUES
  (1, 'pending',  'Pending',  'Payment not received yet'),
  (2, 'paid',     'Paid',     'Payment received in full'),
  (3, 'failed',   'Failed',   'Payment attempt failed'),
  (4, 'refunded', 'Refunded', 'Payment returned to customer')
AS new ON DUPLICATE KEY UPDATE label = new.label, description = new.description;

INSERT INTO payment_methods (id, code, label, description) VALUES
  (1, 'card',          'Card',          'Credit or debit card'),
  (2, 'bank_transfer', 'Bank transfer', 'Direct bank transfer'),
  (3, 'cash',          'Cash',          'Cash on delivery or at counter'),
  (4, 'upi',           'UPI',           'Unified Payments Interface')
AS new ON DUPLICATE KEY UPDATE label = new.label, description = new.description;

INSERT INTO code_sequences (name, next_value) VALUES ('order', 1)
AS new ON DUPLICATE KEY UPDATE next_value = code_sequences.next_value;
