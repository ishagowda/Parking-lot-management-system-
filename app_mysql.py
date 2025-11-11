from flask import Flask, render_template, request, redirect, url_for, flash
import pymysql
from pymysql.cursors import DictCursor
from datetime import date

# =========================
# CONFIG
# =========================
DB_HOST = "127.0.0.1"
DB_PORT = 3306
DB_NAME = "parkinglotdb"
DB_USER = "root"
DB_PASSWORD = "123456789"  # change if needed

app = Flask(__name__)
app.secret_key = "smart_parking_secret_key"

def get_conn():
    return pymysql.connect(
        host=DB_HOST, port=DB_PORT, user=DB_USER, password=DB_PASSWORD,
        database=DB_NAME, charset="utf8mb4",
        cursorclass=DictCursor, autocommit=True
    )

# =========================
# DASHBOARD
# =========================
@app.route("/")
def index():
    conn = None
    slots, pending_tickets, daily_activity = [], [], []
    today = date.today().isoformat()
    summary = {"total_slots": 0, "occupied_slots": 0, "today_revenue": 0}

    try:
        conn = get_conn()
        cur = conn.cursor()

        # Live slots with computed status from pending tickets
        cur.execute("""
            SELECT 
                ps.slot_id,
                ps.slot_number,
                ps.vehicle_type,
                CASE 
                    WHEN EXISTS (
                        SELECT 1 FROM TICKETS t
                        WHERE t.slot_id = ps.slot_id AND t.payment_status='Pending'
                    ) THEN 'Occupied' ELSE 'Available'
                END AS status,
                t.ticket_id,
                v.license_plate,
                t.entry_time
            FROM PARKING_SLOTS ps
            LEFT JOIN TICKETS t 
                ON ps.slot_id = t.slot_id AND t.payment_status='Pending'
            LEFT JOIN VEHICLES v 
                ON t.vehicle_id = v.vehicle_id
            ORDER BY ps.slot_number;
        """)
        slots = cur.fetchall()

        # Pending tickets
        cur.execute("""
            SELECT t.ticket_id, v.license_plate, ps.slot_number, t.entry_time
            FROM TICKETS t
            JOIN VEHICLES v ON t.vehicle_id = v.vehicle_id
            JOIN PARKING_SLOTS ps ON t.slot_id = ps.slot_id
            WHERE t.payment_status='Pending'
            ORDER BY t.entry_time ASC;
        """)
        pending_tickets = cur.fetchall()

        # Today’s activity (entries OR exits today)
        cur.execute("""
            SELECT v.license_plate, ps.slot_number, t.entry_time, t.exit_time,
                   t.duration_hours, t.calculated_amount, t.payment_status
            FROM TICKETS t
            JOIN VEHICLES v ON t.vehicle_id = v.vehicle_id
            JOIN PARKING_SLOTS ps ON t.slot_id = ps.slot_id
            WHERE DATE(t.entry_time)=%s OR (t.exit_time IS NOT NULL AND DATE(t.exit_time)=%s)
            ORDER BY COALESCE(t.exit_time, t.entry_time);
        """, (today, today))
        daily_activity = cur.fetchall()

        # Summary cards
        cur.execute("SELECT COUNT(*) AS c FROM PARKING_SLOTS;")
        summary["total_slots"] = cur.fetchone()["c"]

        cur.execute("SELECT COUNT(DISTINCT slot_id) AS c FROM TICKETS WHERE payment_status='Pending';")
        summary["occupied_slots"] = cur.fetchone()["c"]

        cur.execute("""
            SELECT IFNULL(SUM(p.amount),0) AS amt
            FROM PAYMENTS p
            JOIN TICKETS t ON t.ticket_id = p.ticket_id
            WHERE t.exit_time IS NOT NULL AND DATE(t.exit_time)=%s;
        """, (today,))
        summary["today_revenue"] = cur.fetchone()["amt"]

    except Exception as e:
        flash(f"Dashboard load error: {e}", "danger")
    finally:
        if conn: conn.close()

    return render_template(
        "index.html",
        slots=slots,
        pending_tickets=pending_tickets,
        daily_report_log=daily_activity,
        today=today,
        summary=summary
    )

# =========================
# CHECK-IN
# =========================
@app.route("/checkin", methods=["POST"])
def checkin():
    license_plate = request.form.get("license_plate", "").strip().upper()
    vehicle_type  = request.form.get("vehicle_type", "Car")
    slot_id       = request.form.get("slot_id")

    if not license_plate or not slot_id:
        flash("Please enter license plate and select a slot.", "warning")
        return redirect(url_for("index"))

    conn = None
    try:
        conn = get_conn()
        cur = conn.cursor()

        # Validate slot type + availability (backend safety layer)
        cur.execute("SELECT vehicle_type, status FROM PARKING_SLOTS WHERE slot_id=%s;", (slot_id,))
        slot = cur.fetchone()
        if not slot:
            flash("Invalid slot selected.", "danger")
            return redirect(url_for("index"))
        if slot["status"] == "Occupied":
            flash("That slot is already occupied.", "danger")
            return redirect(url_for("index"))
        if slot["vehicle_type"] != vehicle_type:
            flash(f"This slot is for {slot['vehicle_type']}s only.", "danger")
            return redirect(url_for("index"))

        # Find or create vehicle
        cur.execute("SELECT vehicle_id FROM VEHICLES WHERE license_plate=%s;", (license_plate,))
        row = cur.fetchone()
        if row:
            vehicle_id = row["vehicle_id"]
        else:
            cur.execute("INSERT INTO VEHICLES (license_plate, vehicle_type) VALUES (%s,%s);",
                        (license_plate, vehicle_type))
            vehicle_id = cur.lastrowid

        # Create ticket (triggers keep slot statuses in sync if you enabled them)
        cur.execute("""
            INSERT INTO TICKETS (vehicle_id, slot_id, entry_time, payment_status)
            VALUES (%s, %s, NOW(), 'Pending');
        """, (vehicle_id, slot_id))

        flash("✅ Vehicle checked in successfully.", "success")

    except Exception as e:
        flash(f"Check-in failed: {e}", "danger")
    finally:
        if conn: conn.close()

    return redirect(url_for("index"))

# =========================
# CHECK-OUT
# =========================
@app.route("/checkout", methods=["POST"])
def checkout():
    ticket_id = request.form.get("ticket_id")
    if not ticket_id:
        flash("Ticket ID required.", "warning")
        return redirect(url_for("index"))

    conn = None
    try:
        conn = get_conn()
        cur = conn.cursor()

        cur.execute("SELECT ticket_id, payment_status FROM TICKETS WHERE ticket_id=%s;", (ticket_id,))
        t = cur.fetchone()
        if not t:
            flash("Invalid ticket ID.", "danger")
            return redirect(url_for("index"))
        if t["payment_status"] == "Paid":
            flash("This ticket is already paid.", "info")
            return redirect(url_for("index"))

        # Set exit_time (billing trigger computes hours & amount)
        cur.execute("UPDATE TICKETS SET exit_time=NOW() WHERE ticket_id=%s;", (ticket_id,))
        cur.execute("SELECT calculated_amount FROM TICKETS WHERE ticket_id=%s;", (ticket_id,))
        amount = cur.fetchone()["calculated_amount"]

        cur.execute("INSERT INTO PAYMENTS (ticket_id, amount, payment_time) VALUES (%s,%s,NOW());", (ticket_id, amount))
        cur.execute("UPDATE TICKETS SET payment_status='Paid' WHERE ticket_id=%s;", (ticket_id,))

        flash(f"✅ Checked out successfully. Amount = ₹{amount}", "success")

    except Exception as e:
        flash(f"Checkout failed: {e}", "danger")
    finally:
        if conn: conn.close()

    return redirect(url_for("index"))

# =========================
# REPORTS
# =========================
@app.route("/reports")
def reports():
    conn = None
    tickets, revenue = [], []
    totals = {"Total_Tickets": 0, "Total_Hours": 0, "Total_Revenue": 0}

    try:
        conn = get_conn()
        cur = conn.cursor()

        # View returns Car & Bike rows (even zero totals)
        cur.execute("SELECT vehicle_type, Total_Tickets, Total_Hours, Total_Revenue FROM vw_revenue_summary;")
        revenue = cur.fetchall()

        # Overall totals (paid)
        cur.execute("""
            SELECT COUNT(ticket_id) AS Total_Tickets,
                   IFNULL(SUM(duration_hours),0) AS Total_Hours,
                   IFNULL(SUM(calculated_amount),0) AS Total_Revenue
            FROM TICKETS
            WHERE payment_status='Paid';
        """)
        totals = cur.fetchone()

        # Detailed log
        cur.execute("""
            SELECT t.ticket_id, v.license_plate, ps.slot_number,
                   t.entry_time, t.exit_time, t.duration_hours,
                   IFNULL(t.calculated_amount,0) AS calculated_amount,
                   t.payment_status
            FROM TICKETS t
            JOIN VEHICLES v ON t.vehicle_id=v.vehicle_id
            JOIN PARKING_SLOTS ps ON t.slot_id=ps.slot_id
            ORDER BY t.entry_time DESC;
        """)
        tickets = cur.fetchall()

    except Exception as e:
        flash(f"Report load error: {e}", "danger")
    finally:
        if conn: conn.close()

    return render_template("reports.html", tickets=tickets, revenue=revenue, totals=totals)

# =========================
# MAIN
# =========================
if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000, debug=True)
