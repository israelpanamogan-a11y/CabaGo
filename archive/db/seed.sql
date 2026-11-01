-- ============================================================
-- CabaGo — demo seed data (matches the seeded UI content)
-- Apply with:  psql -U postgres -h localhost -d cabago -f seed.sql
-- Safe to re-run only when tables are empty; guarded below.
-- ============================================================

-- Restaurants: The Good Bowl, Bun & Beyond, Plazza Kitchen
INSERT INTO restaurants (name, cuisine, tags, description, image_url, badge, rating, rating_count, price_range, delivery_fee, delivery_time_min, delivery_time_max, category, is_featured)
SELECT * FROM (VALUES
    ('The Good Bowl', 'healthy', 'Healthy · Bowls · Feel-good food',
     'Feel-good bowls made with market-fresh ingredients.',
     'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=60',
     'LOCAL FAVORITE', 4.9, 214, chr(8369) || '65-250', 0, 20, 30, 'healthy', TRUE),
    ('Bun & Beyond', 'burgers', 'American · Burgers · Comfort food',
     'Smashed patties and crinkle fries, stacked high.',
     'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60',
     '20% OFF YOUR FIRST ORDER', 4.8, 168, chr(8369) || '75-200', 49, 15, 25, 'burgers', TRUE),
    ('Plazza Kitchen', 'pizza', 'Italian · Wood-fired Pizza · Pasta',
     'Neapolitan pies straight from a wood-fired oven.',
     'https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60',
     'A NEIGHBORHOOD CLASSIC', 4.9, 312, chr(8369) || '200-450', 0, 25, 35, 'pizza', TRUE)
) AS new(name, cuisine, tags, description, image_url, badge, rating, rating_count, price_range, delivery_fee, delivery_time_min, delivery_time_max, category, is_featured)
WHERE NOT EXISTS (SELECT 1 FROM restaurants r WHERE r.name = new.name);

-- Menu items per restaurant
INSERT INTO menu_items (restaurant_id, name, description, price, calories, image_url, tag, is_bestseller)
SELECT r.id, v.name, v.description, v.price, v.calories, v.image_url, v.tag, v.is_bestseller
FROM restaurants r
JOIN (VALUES
    ('The Good Bowl',  'Salmon sunshine bowl', 'Lemon rice · citrus glaze', 245.00, 620,
     'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=60',
     'BESTSELLER', TRUE),
    ('The Good Bowl',  'Harvest crunch salad', 'Crisper greens · citrus vinaigrette', 195.00, 430,
     'https://images.unsplash.com/photo-1540189549336-e6e99c3679fe?auto=format&fit=crop&w=800&q=60',
     'FRESH PICK', FALSE),
    ('The Good Bowl',  'Homemade lemonade', 'Fresh · 16oz', 65.00, 110,
     NULL, NULL, FALSE),
    ('Bun & Beyond',   'Double smash burger', 'Smashed patties · secret sauce · fries', 189.00, 720,
     'https://images.unsplash.com/photo-1568901346375-23c9450c58cd?auto=format&fit=crop&w=800&q=60',
     'COMFORT PICK', FALSE),
    ('Plazza Kitchen', 'Wood-fired margherita', 'San Marzano · fior di latte', 225.00, 580,
     'https://images.unsplash.com/photo-1574071318508-1cdbab80d002?auto=format&fit=crop&w=800&q=60',
     'LOCAL ITALIAN', TRUE),
    ('Plazza Kitchen', 'Burrata rigatoni', 'Pan-seared · burrata crown', 285.00, 610,
     'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=60',
     'CULT FAVE', FALSE)
) AS v(restaurant, name, description, price, calories, image_url, tag, is_bestseller)
ON v.restaurant = r.name
WHERE NOT EXISTS (SELECT 1 FROM menu_items m WHERE m.name = v.name);

-- Promo codes
INSERT INTO promo_codes (code, discount_type, discount_value, min_order, is_active, description)
VALUES
    ('HELLOCABA', 'fixed',   100.00, 500.00, TRUE, chr(8369) || '100 off your first order of ' || chr(8369) || '500+'),
    ('LUNCHLOVE', 'percent', 25.00, 500.00, TRUE, 'Save 25% on lunch orders of ' || chr(8369) || '500+')
ON CONFLICT (code) DO NOTHING;


-- ============================================================
-- Per-user data (only for users that exist)
-- ============================================================

INSERT INTO addresses (user_id, label, street, apt, city, is_default)
VALUES (1, 'Home', 'M.R. Palma Street', 'Purok 2', 'Cabadbaran City', TRUE)
ON CONFLICT DO NOTHING;

-- A delivered "last week lunch" order, matching the reorder band in the UI
-- (Salmon bowl 245 + Harvest salad 195 + Lemonade 65 = 505 subtotal; LUNCHLOVE -126.25)
INSERT INTO orders (user_id, restaurant_id, status, subtotal, delivery_fee, service_fee, discount, total, promo_code, placed_at, delivered_at)
SELECT
    1,
    (SELECT id FROM restaurants WHERE name = 'The Good Bowl'),
    'delivered', 505.00, 0, 45.00, 126.25, 423.75, 'LUNCHLOVE',
    NOW() - INTERVAL '7 days', NOW() - INTERVAL '7 days' + INTERVAL '28 minutes'
WHERE EXISTS (SELECT 1 FROM users WHERE id = 1)
  AND NOT EXISTS (SELECT 1 FROM orders o WHERE o.user_id = 1);

INSERT INTO order_items (order_id, menu_item_id, quantity, unit_price)
SELECT o.id, m.id, v.quantity, v.unit_price
FROM orders o
JOIN restaurants r ON r.id = o.restaurant_id
JOIN menu_items m ON m.restaurant_id = r.id
JOIN (VALUES
    ('Salmon sunshine bowl', 1, 245.00),
    ('Harvest crunch salad', 1, 195.00),
    ('Homemade lemonade',    1,  65.00)
) AS v(name, quantity, unit_price) ON v.name = m.name
WHERE o.user_id = 1 AND o.status = 'delivered'
  AND NOT EXISTS (SELECT 1 FROM order_items oi WHERE oi.order_id = o.id);

INSERT INTO order_status_history (order_id, status, note, created_at)
SELECT id, 'delivered', 'Enjoyed and re-addable in a single click.', delivered_at
FROM orders
WHERE user_id = 1 AND status = 'delivered'
  AND NOT EXISTS (SELECT 1 FROM order_status_history h WHERE h.order_id = orders.id);
