-- 002_customers.sql
-- Customers (business and retail buyers) and their addresses.
-- Reversible by 002_customers_down.sql.

-- customer_type is a small closed set, so a CHECK is enough (lookup tables are used
-- for statuses that operations may extend). The second CHECK keeps business rows honest:
-- a business customer must have a company name.
CREATE TABLE customers (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  customer_code VARCHAR(12) NOT NULL,
  customer_type VARCHAR(10) NOT NULL,
  company_name VARCHAR(150) NULL,
  contact_first_name VARCHAR(60) NOT NULL,
  contact_last_name VARCHAR(60) NOT NULL,
  email VARCHAR(150) NOT NULL,
  phone VARCHAR(30) NULL,
  is_active TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_customers_customer_code (customer_code),
  UNIQUE KEY uq_customers_email (email),
  CONSTRAINT chk_customers_type CHECK (customer_type IN ('business', 'retail')),
  CONSTRAINT chk_customers_business_name CHECK (customer_type <> 'business' OR company_name IS NOT NULL),
  CONSTRAINT chk_customers_is_active CHECK (is_active IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Customers (business and retail); customer_code and email are natural keys';

-- Addresses are owned by a customer: CASCADE on customer delete is safe because an
-- address has no meaning without its customer. Orders that referenced an address get
-- shipping_address_id = NULL (SET NULL) so historical orders survive.
CREATE TABLE customer_addresses (
  id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  customer_id BIGINT UNSIGNED NOT NULL,
  address_type VARCHAR(10) NOT NULL,
  line1 VARCHAR(150) NOT NULL,
  line2 VARCHAR(150) NULL,
  city VARCHAR(80) NOT NULL,
  state VARCHAR(80) NOT NULL,
  postal_code VARCHAR(12) NOT NULL,
  country CHAR(2) NOT NULL DEFAULT 'IN',
  is_default TINYINT(1) NOT NULL DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_customer_addresses_customer_type (customer_id, address_type),
  CONSTRAINT fk_customer_addresses_customer FOREIGN KEY (customer_id)
    REFERENCES customers (id) ON DELETE CASCADE ON UPDATE RESTRICT,
  CONSTRAINT chk_customer_addresses_type CHECK (address_type IN ('billing', 'shipping')),
  CONSTRAINT chk_customer_addresses_is_default CHECK (is_default IN (0, 1))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci
  COMMENT='Billing and shipping addresses per customer';
