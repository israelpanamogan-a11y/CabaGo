import os
import re
import secrets
from functools import wraps
from urllib.parse import unquote, urlparse

import pg8000.dbapi
from dotenv import load_dotenv
from flask import Flask, flash, g, redirect, render_template, request, session, url_for
from werkzeug.security import check_password_hash, generate_password_hash

load_dotenv()

app = Flask(__name__)
app.secret_key = os.environ.get("SECRET_KEY", secrets.token_hex(32))

DATABASE_URL = os.environ.get(
    "DATABASE_URL",
    "postgresql://postgres:postgres@localhost:5432/speedy_drop",
)
DATABASE = urlparse(DATABASE_URL)

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$") 

def get_db():
    if "db" not in g:
        g.db = pg8000.dbapi.connect(
            user=unquote(DATABASE.username or ""),
            password=unquote(DATABASE.password or ""),
            host=DATABASE.hostname or "localhost",
            port=DATABASE.port or 5432,
            database=DATABASE.path.lstrip("/") or None,
        )
        g.db.autocommit = True
    return g.db

@app.teardown_appcontext
def close_db(_exc):
    db = g.pop("db", None)
    if db is not None:
        db.close()

@app.before_request
def set_csrf_token():
    if "csrf_token" not in session:
        session["csrf_token"] = secrets.token_hex(32)

def csrf_token():
    return session.get("csrf_token", "")

app.jinja_env.globals["csrf_token"] = csrf_token

ORDER_STATUSES = ("pending", "preparing", "on_the_way", "delivered", "cancelled")

def row_dicts(cur):
    columns = [column[0] for column in cur.description]
    return [dict(zip(columns, row)) for row in cur.fetchall()]

def query_dicts(sql, params=()):
    cur = get_db().cursor()
    cur.execute(sql, params)
    rows = row_dicts(cur)
    cur.close()
    return rows

def current_user():
    user_id = session.get("user_id")
    if not user_id:
        return None
    rows = query_dicts("SELECT * FROM users WHERE id = %s", (user_id,))
    return rows[0] if rows else None

def admin_required(view):
    @wraps(view)
    def wrapped(*args, **kwargs):
        user = current_user()
        if user is None:
            flash("Please sign in first.", "error")
            return redirect(url_for("login_page"))
        if user["role"] != "admin":
            flash("That area is for CabaGo admins only.", "error")
            return redirect(url_for("dashboard"))
        return view(*args, **kwargs)
    return wrapped

def as_float(value, default=0.0):
    try:
        return float(value)
    except (TypeError, ValueError):
        return default

def as_int(value, default=None):
    try:
        return int(value)
    except (TypeError, ValueError):
        return default

@app.get("/")
def landing():
    return render_template("landing.html")

@app.get("/login")
def login_page():
    if session.get("user_id"):
        return redirect(url_for("dashboard"))
    return render_template("login.html")

@app.post("/login")
def login_submit():
    if request.form.get("csrf_token") != session.get("csrf_token"):
        return render_template("login.html", error="Session expired. Please try again."), 400

    email = request.form.get("email", "").strip().lower()
    password = request.form.get("password", "")

    if not email or not password:
        return render_template("login.html", error="Please enter your email and password."), 400

    db = get_db()
    cur = db.cursor()
    cur.execute("SELECT * FROM users WHERE email = %s", (email,))
    user = cur.fetchone()
    if user is not None:
        user = dict(zip((column[0] for column in cur.description), user))
    cur.close()

    if user is None or not check_password_hash(user["password_hash"], password):
        return render_template("login.html", error="Invalid email or password."), 401

    session["user_id"] = user["id"]
    session["user_name"] = user["full_name"]
    session["user_role"] = user["role"]
    flash("Welcome back! You are signed in.", "success")
    if user["role"] == "admin":
        return redirect(url_for("admin_console"))
    return redirect(url_for("dashboard"))

@app.route("/register", methods=["GET", "POST"])
def register():
    if request.method == "POST":
        if request.form.get("csrf_token") != session.get("csrf_token"):
            return render_template("register.html", error="Session expired. Please try again."), 400

        full_name = request.form.get("full_name", "").strip()
        last_name = request.form.get("last_name", "").strip()
        if full_name and last_name:
            full_name = f"{full_name} {last_name}"
        email = request.form.get("email", "").strip().lower()
        phone = request.form.get("phone", "").strip()
        address = request.form.get("address", "").strip()
        password = request.form.get("password", "")
        confirm = request.form.get("confirm_password", "")

        if not full_name or not email or not password:
            return render_template(
                "register.html",
                error="All fields marked required must be filled in.",
                form=request.form,
            ), 400

        if not EMAIL_RE.match(email):
            return render_template(
                "register.html", error="Please enter a valid email address.", form=request.form
            ), 400

        if len(password) < 8:
            return render_template(
                "register.html",
                error="Password must be at least 8 characters long.",
                form=request.form,
            ), 400

        if password != confirm:
            return render_template(
                "register.html", error="Passwords do not match.", form=request.form
            ), 400

        db = get_db()
        cur = db.cursor()
        cur.execute("SELECT id FROM users WHERE email = %s", (email,))
        if cur.fetchone():
            cur.close()
            return render_template(
                "register.html",
                error="An account with that email already exists. Please sign in.",
                form=request.form,
            ), 409

        cur.execute(
            """
            INSERT INTO users (full_name, email, phone, address, password_hash)
            VALUES (%s, %s, %s, %s, %s)
            RETURNING id
            """,
            (full_name, email, phone, address, generate_password_hash(password)),
        )
        user_id = cur.fetchone()[0]
        cur.close()

        session["user_id"] = user_id
        session["user_name"] = full_name
        session["user_role"] = "customer"
        flash("Account created. Welcome to CabaGo!", "success")
        return redirect(url_for("dashboard"))

    return render_template("register.html")

@app.get("/dashboard")
def dashboard():
    if not session.get("user_id"):
        flash("Please sign in to view your dashboard.", "error")
        return redirect(url_for("login_page"))
    return render_template("dashboard.html")

# ------------------------------------------------------------------
# Admin console
# ------------------------------------------------------------------

@app.get("/admin")
@admin_required
def admin_console():
    db = get_db()

    stats = {}
    queries = {
        "users": "SELECT COUNT(*) FROM users",
        "admins": "SELECT COUNT(*) FROM users WHERE role = 'admin'",
        "restaurants": "SELECT COUNT(*) FROM restaurants",
        "dishes": "SELECT COUNT(*) FROM menu_items",
        "orders": "SELECT COUNT(*) FROM orders",
        "open_orders": "SELECT COUNT(*) FROM orders WHERE status IN ('pending', 'preparing', 'on_the_way')",
        "revenue": "SELECT COALESCE(SUM(total), 0) FROM orders WHERE status = 'delivered'",
    }
    for key, sql in queries.items():
        cur = db.cursor()
        cur.execute(sql)
        stats[key] = cur.fetchone()[0]
        cur.close()

    users = query_dicts(
        """
        SELECT u.id, u.full_name, u.email, u.phone, u.role, u.created_at,
               COUNT(o.id) AS order_count,
               COALESCE(SUM(o.total), 0) AS total_spent
        FROM users u
        LEFT JOIN orders o ON o.user_id = u.id
        GROUP BY u.id, u.full_name, u.email, u.phone, u.role, u.created_at
        ORDER BY u.id
        """
    )

    restaurants = query_dicts(
        """
        SELECT r.*, COUNT(m.id) AS item_count
        FROM restaurants r
        LEFT JOIN menu_items m ON m.restaurant_id = r.id
        GROUP BY r.id
        ORDER BY r.id
        """
    )

    dishes = query_dicts(
        """
        SELECT m.*, r.name AS restaurant_name
        FROM menu_items m
        JOIN restaurants r ON r.id = m.restaurant_id
        ORDER BY r.name, m.id
        """
    )

    orders = query_dicts(
        """
        SELECT o.*, u.full_name AS customer_name, r.name AS restaurant_name,
               COALESCE(string_agg(m.name || ' x' || oi.quantity, ', ' ORDER BY oi.id), '') AS items_summary
        FROM orders o
        JOIN users u ON u.id = o.user_id
        LEFT JOIN restaurants r ON r.id = o.restaurant_id
        LEFT JOIN order_items oi ON oi.order_id = o.id
        LEFT JOIN menu_items m ON m.id = oi.menu_item_id
        GROUP BY o.id, u.full_name, r.name
        ORDER BY o.placed_at DESC
        """
    )

    promos = query_dicts("SELECT * FROM promo_codes ORDER BY code")

    return render_template(
        "admin.html",
        stats=stats,
        users=users,
        restaurants=restaurants,
        dishes=dishes,
        orders=orders,
        promos=promos,
        statuses=ORDER_STATUSES,
    )


# ----- Users -----

@app.post("/admin/users/<int:user_id>/role")
@admin_required
def admin_set_role(user_id):
    role = request.form.get("role", "")
    if role not in ("customer", "admin"):
        flash("Unknown role.", "error")
    elif user_id == session.get("user_id"):
        flash("You can't change your own role.", "error")
    else:
        cur = get_db().cursor()
        cur.execute("UPDATE users SET role = %s WHERE id = %s", (role, user_id))
        cur.close()
        flash(f"Role updated to {role}.", "success")
    return redirect(url_for("admin_console") + "#users")


@app.post("/admin/users/<int:user_id>/delete")
@admin_required
def admin_delete_user(user_id):
    if user_id == session.get("user_id"):
        flash("You can't delete your own account while signed in.", "error")
        return redirect(url_for("admin_console") + "#users")

    cur = get_db().cursor()
    cur.execute("DELETE FROM users WHERE id = %s", (user_id,))
    removed = cur.rowcount
    cur.close()
    if removed:
        flash("User deleted (their addresses, orders, and favorites went with them).", "success")
    else:
        flash("User not found.", "error")
    return redirect(url_for("admin_console") + "#users")


# ----- Restaurants -----

def restaurant_fields():
    return {
        "name": request.form.get("name", "").strip(),
        "cuisine": request.form.get("cuisine", "").strip() or "all",
        "tags": request.form.get("tags", "").strip(),
        "description": request.form.get("description", "").strip(),
        "image_url": request.form.get("image_url", "").strip(),
        "badge": request.form.get("badge", "").strip(),
        "rating": as_float(request.form.get("rating"), 0.0),
        "rating_count": as_int(request.form.get("rating_count"), 0) or 0,
        "price_range": request.form.get("price_range", "").strip(),
        "delivery_fee": as_float(request.form.get("delivery_fee"), 0.0),
        "delivery_time_min": as_int(request.form.get("delivery_time_min"), 20) or 20,
        "delivery_time_max": as_int(request.form.get("delivery_time_max"), 40) or 40,
        "category": request.form.get("category", "").strip() or "all",
        "is_featured": bool(request.form.get("is_featured")),
    }


@app.post("/admin/restaurants/add")
@admin_required
def admin_add_restaurant():
    fields = restaurant_fields()
    if not fields["name"]:
        flash("Restaurant name is required.", "error")
        return redirect(url_for("admin_console") + "#restaurants")

    cur = get_db().cursor()
    cur.execute(
        """
        INSERT INTO restaurants
            (name, cuisine, tags, description, image_url, badge, rating, rating_count,
             price_range, delivery_fee, delivery_time_min, delivery_time_max, category, is_featured)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s, %s)
        """,
        (fields["name"], fields["cuisine"], fields["tags"], fields["description"],
         fields["image_url"], fields["badge"], fields["rating"], fields["rating_count"],
         fields["price_range"], fields["delivery_fee"], fields["delivery_time_min"],
         fields["delivery_time_max"], fields["category"], fields["is_featured"]),
    )
    cur.close()
    flash(f"Restaurant '{fields['name']}' added.", "success")
    return redirect(url_for("admin_console") + "#restaurants")


@app.post("/admin/restaurants/<int:restaurant_id>/edit")
@admin_required
def admin_edit_restaurant(restaurant_id):
    fields = restaurant_fields()
    if not fields["name"]:
        flash("Restaurant name is required.", "error")
        return redirect(url_for("admin_console") + "#restaurants")

    cur = get_db().cursor()
    cur.execute(
        """
        UPDATE restaurants SET
            name = %s, cuisine = %s, tags = %s, description = %s,
            image_url = %s, badge = %s, rating = %s,
            rating_count = %s, price_range = %s,
            delivery_fee = %s, delivery_time_min = %s,
            delivery_time_max = %s, category = %s,
            is_featured = %s
        WHERE id = %s
        """,
        (fields["name"], fields["cuisine"], fields["tags"], fields["description"],
         fields["image_url"], fields["badge"], fields["rating"], fields["rating_count"],
         fields["price_range"], fields["delivery_fee"], fields["delivery_time_min"],
         fields["delivery_time_max"], fields["category"], fields["is_featured"],
         restaurant_id),
    )
    cur.close()
    flash(f"Restaurant '{fields['name']}' updated.", "success")
    return redirect(url_for("admin_console") + "#restaurants")


@app.post("/admin/restaurants/<int:restaurant_id>/delete")
@admin_required
def admin_delete_restaurant(restaurant_id):
    cur = get_db().cursor()
    cur.execute("DELETE FROM restaurants WHERE id = %s", (restaurant_id,))
    removed = cur.rowcount
    cur.close()
    if removed:
        flash("Restaurant deleted (its dishes went with it).", "success")
    else:
        flash("Restaurant not found.", "error")
    return redirect(url_for("admin_console") + "#restaurants")


# ----- Menu items -----

def dish_fields():
    return {
        "restaurant_id": as_int(request.form.get("restaurant_id")),
        "name": request.form.get("name", "").strip(),
        "description": request.form.get("description", "").strip(),
        "price": as_float(request.form.get("price"), 0.0),
        "calories": as_int(request.form.get("calories")),
        "image_url": request.form.get("image_url", "").strip(),
        "tag": request.form.get("tag", "").strip() or None,
        "is_bestseller": bool(request.form.get("is_bestseller")),
    }


@app.post("/admin/menu/add")
@admin_required
def admin_add_dish():
    fields = dish_fields()
    if not fields["name"] or not fields["restaurant_id"]:
        flash("A dish needs a name and a restaurant.", "error")
        return redirect(url_for("admin_console") + "#menu")

    cur = get_db().cursor()
    cur.execute(
        """
        INSERT INTO menu_items (restaurant_id, name, description, price, calories, image_url, tag, is_bestseller)
        VALUES (%s, %s, %s, %s, %s, %s, %s, %s)
        """,
        (fields["restaurant_id"], fields["name"], fields["description"], fields["price"],
         fields["calories"], fields["image_url"], fields["tag"], fields["is_bestseller"]),
    )
    cur.close()
    flash(f"Dish '{fields['name']}' added.", "success")
    return redirect(url_for("admin_console") + "#menu")


@app.post("/admin/menu/<int:dish_id>/edit")
@admin_required
def admin_edit_dish(dish_id):
    fields = dish_fields()
    if not fields["name"] or not fields["restaurant_id"]:
        flash("A dish needs a name and a restaurant.", "error")
        return redirect(url_for("admin_console") + "#menu")

    cur = get_db().cursor()
    cur.execute(
        """
        UPDATE menu_items SET
            restaurant_id = %s, name = %s, description = %s,
            price = %s, calories = %s, image_url = %s,
            tag = %s, is_bestseller = %s
        WHERE id = %s
        """,
        (fields["restaurant_id"], fields["name"], fields["description"], fields["price"],
         fields["calories"], fields["image_url"], fields["tag"], fields["is_bestseller"],
         dish_id),
    )
    cur.close()
    flash(f"Dish '{fields['name']}' updated.", "success")
    return redirect(url_for("admin_console") + "#menu")


@app.post("/admin/menu/<int:dish_id>/delete")
@admin_required
def admin_delete_dish(dish_id):
    cur = get_db().cursor()
    cur.execute("DELETE FROM menu_items WHERE id = %s", (dish_id,))
    removed = cur.rowcount
    cur.close()
    if removed:
        flash("Dish removed from the menu.", "success")
    else:
        flash("Dish not found.", "error")
    return redirect(url_for("admin_console") + "#menu")


# ----- Orders -----

@app.post("/admin/orders/<int:order_id>/status")
@admin_required
def admin_order_status(order_id):
    status = request.form.get("status", "")
    if status not in ORDER_STATUSES:
        flash("Unknown order status.", "error")
        return redirect(url_for("admin_console") + "#orders")

    db = get_db()
    cur = db.cursor()
    cur.execute("UPDATE orders SET status = %s WHERE id = %s", (status, order_id))
    cur.execute(
        "INSERT INTO order_status_history (order_id, status, note) VALUES (%s, %s, %s)",
        (order_id, status, "Updated by admin console."),
    )
    cur.close()
    flash(f"Order #{order_id} marked as {status.replace('_', ' ')}.", "success")
    return redirect(url_for("admin_console") + "#orders")


@app.post("/admin/orders/<int:order_id>/delete")
@admin_required
def admin_delete_order(order_id):
    cur = get_db().cursor()
    cur.execute("DELETE FROM orders WHERE id = %s", (order_id,))
    removed = cur.rowcount
    cur.close()
    if removed:
        flash(f"Order #{order_id} deleted.", "success")
    else:
        flash("Order not found.", "error")
    return redirect(url_for("admin_console") + "#orders")


# ----- Promo codes -----

@app.post("/admin/promos/add")
@admin_required
def admin_add_promo():
    code = request.form.get("code", "").strip().upper()
    discount_type = request.form.get("discount_type", "")
    discount_value = as_float(request.form.get("discount_value"), 0.0)
    min_order = as_float(request.form.get("min_order"), 0.0)
    description = request.form.get("description", "").strip()

    if not code or discount_type not in ("percent", "fixed") or discount_value <= 0:
        flash("A promo needs a code, a valid type, and a value above zero.", "error")
        return redirect(url_for("admin_console") + "#promos")

    cur = get_db().cursor()
    cur.execute("SELECT 1 FROM promo_codes WHERE code = %s", (code,))
    if cur.fetchone():
        cur.close()
        flash(f"Promo code {code} already exists.", "error")
        return redirect(url_for("admin_console") + "#promos")

    cur.execute(
        """
        INSERT INTO promo_codes (code, discount_type, discount_value, min_order, is_active, description)
        VALUES (%s, %s, %s, %s, TRUE, %s)
        """,
        (code, discount_type, discount_value, min_order, description),
    )
    cur.close()
    flash(f"Promo code {code} is live.", "success")
    return redirect(url_for("admin_console") + "#promos")


@app.post("/admin/promos/<code>/toggle")
@admin_required
def admin_toggle_promo(code):
    cur = get_db().cursor()
    cur.execute("UPDATE promo_codes SET is_active = NOT is_active WHERE code = %s", (code,))
    cur.close()
    flash(f"Promo code {code} toggled.", "success")
    return redirect(url_for("admin_console") + "#promos")


@app.post("/admin/promos/<code>/delete")
@admin_required
def admin_delete_promo(code):
    cur = get_db().cursor()
    cur.execute("DELETE FROM promo_codes WHERE code = %s", (code,))
    cur.close()
    flash(f"Promo code {code} deleted.", "success")
    return redirect(url_for("admin_console") + "#promos")


@app.post("/logout")
def logout():
    session.clear()
    flash("You have been signed out.", "success")
    return redirect(url_for("login_page"))

if __name__ == "__main__":
    app.run(debug=True)