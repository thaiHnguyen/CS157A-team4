# CS157AProject - Team 4

FitTrack: Gym Membership System

## Team Members - Email - Functional Requirements 
- Wesley Kieu (lead) (wesley.kieu@sjsu.edu): 1.1.4, 1.1.5, 1.2.1, 1.2.2 
- Thai Nguyen (thai.nguyen02@sjsu.edu): 1.1.1, 1.1.2, 1.1.3, 1.1.6, 1.1.7, 1.1.8 
- Hari Sowmith Reddy Vedanaparthi (harisowmithreddy.vedanaparthi@sjsu.edu): 1.3.1, 1.3.2, 1.3.3, 1.3.4 

FitTrack is a three-tier web application for running a gym. Browser pages are JSPs on Apache Tomcat 10.1, the SQL lives in Java DAO classes, and the data is stored in MySQL 8.0 and accessed over JDBC. Members, trainers, and staff all sign in on the same page and each role gets its own dashboard.

## Features

**Member**
- Register and log in (FR 1.1.1)
- Update profile (FR 1.1.2)
- View, buy, and renew a membership; each purchase inserts a Membership and a Payment row in one transaction (FR 1.1.3)
- Browse upcoming classes with filters and remaining spots (FR 1.1.4)
- Book a class inside a transaction that locks the class row, so the last spot cannot be taken twice (FR 1.1.5)
- Cancel a booking as a soft delete: `Status = 'CANCELLED'` (FR 1.1.6)
- Check in for a gym visit or a booked class (FR 1.1.7) and view attendance history (FR 1.1.8)

**Trainer**
- View assigned classes and the roster of booked members (FR 1.2.1)
- Mark members as attended (FR 1.2.2)

**Staff**
- Manage members and memberships; deactivate or reactivate accounts with `UserAccount.IsActive` (FR 1.3.1)
- Create and edit membership tiers (FR 1.3.2)
- Add and edit trainers (FR 1.3.3)
- Manage class types and the class schedule (FR 1.3.4)

## Database

The `fittrack` database has 11 tables:

`UserAccount`, `Member`, `Staff`, `Trainer`, `MembershipTier`, `Membership`, `Payment`, `ClassType`, `Class`, `Booking`, `Attendance`

- `Member`, `Staff`, and `Trainer` are subclasses of `UserAccount` (ISA). `UserId` is both their primary key and their foreign key.
- `Payment` is a weak entity of `Membership`, with primary key `(MembershipId, PaymentNo)`.
- Nothing is hard-deleted from the app. Cancelled bookings keep `Status = 'CANCELLED'`, and deactivated accounts keep `IsActive = FALSE`, so history is preserved.
- Every table is seeded with at least 10 rows.

## How to set up and run

### 1. Get the code

```bash
git clone https://github.com/thaiHnguyen/CS157A-team4.git
```

### 2. Create the database

1. Open MySQL Workbench and connect to your local server as `root`.
2. **File > Open SQL Script > `sql/01_setup.sql`**, then click the lightning bolt to run it all. This creates the `fittrack` database, all 11 tables with their keys and constraints, and the sample data. The last result grid lists every table with a row count greater than zero.
3. Optional, for the check-in and attendance demo: run `sql/02_checkin_demo.sql`. It adds demo classes around the current time.

From the command line instead (Windows, run from the repository folder):

```bat
"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p < sql\01_setup.sql
"C:\Program Files\MySQL\MySQL Server 8.0\bin\mysql.exe" -u root -p < sql\02_checkin_demo.sql
```

`01_setup.sql` drops and rebuilds the `fittrack` database every time, so re-running it resets all data. It does not touch any other database on your server.

### 3. Set the database password

1. Go to `fittrack/src/main/webapp/WEB-INF/`.
2. Copy `.env.example` to a new file named `.env` in the same folder.
3. Put your MySQL user and password in it:

```
DB_USER=root
DB_PASSWORD=your_mysql_password
```

`.env` is listed in `.gitignore`, so the password is never committed. `WEB-INF/jspf/common.jspf` reads it every time a page connects to MySQL.

- `WEB-INF/.env not found`: the file is missing or not next to `.env.example`.
- `Access denied for user 'root'`: the password in `.env` is wrong.

### 4. Import the project

**Eclipse**
1. **File > Import > General > Existing Projects into Workspace**, then choose the `fittrack` folder inside the clone.
2. **Window > Preferences > Server > Runtime Environments > Add > Apache Tomcat v10.1**, then point it at your Tomcat install folder.
3. Make sure **Project > Build Automatically** is checked so Eclipse compiles `src/main/java` into `WEB-INF/classes`.

**VS Code (Community Server Connector)**
1. Right-click Tomcat > **Add Deployment > Exploded**, then select `fittrack/src/main/webapp`.
2. VS Code does not compile Java. After changing any `.java` file, run `build.cmd` (Windows) or `./build.sh` (Mac/Linux) from the `fittrack` folder, then **Publish Server (Full)**.

### 5. Start the server

1. Eclipse: in the **Servers** tab, add a Tomcat v10.1 server, add the `fittrack` project, then right-click > **Start**. After pulling new code, use **Clean...** and then **Restart**.
2. Open <http://localhost:8080/fittrack/>.

### 6. Log in with a demo account

All demo accounts use the password **`demo123`**.

| Role | Email | What to try |
|---|---|---|
| Member | thai.nguyen@example.com | Schedule, booking, cancel, check-in, history, profile, membership |
| Trainer | robert.pattinson@fittrack.test | My classes, roster, take attendance |
| Staff | nina.alvarez@fittrack.test | Manage members, tiers, trainers, classes |

## Repository structure

```text
CS157A-team4/
├── README.md
├── .gitignore                    ignores .env and Eclipse/Tomcat files
├── sql/
│   ├── 01_setup.sql              database, 11 tables, constraints, sample data (re-run to reset)
│   └── 02_checkin_demo.sql       optional check-in/attendance demo classes
└── fittrack/                     the web project
    ├── build.cmd / build.sh      compile Java for VS Code
    ├── src/main/java/fittrack/
    │   ├── model/                one class per row type (UserAccount, GymClass, Booking, ...)
    │   └── dao/                  one DAO per table; all SQL lives here
    └── src/main/webapp/
        ├── index.jsp             public landing page
        ├── login.jsp             FR 1.1.1 sign in (all roles)
        ├── register.jsp          FR 1.1.1 member sign-up
        ├── home.jsp              role dashboard
        ├── profile.jsp           FR 1.1.2
        ├── membership.jsp        FR 1.1.3
        ├── schedule.jsp          FR 1.1.4
        ├── book.jsp              FR 1.1.5
        ├── cancel.jsp            FR 1.1.6
        ├── checkin.jsp           FR 1.1.7, 1.1.8
        ├── trainer.jsp           FR 1.2.1, 1.2.2
        ├── staff-members.jsp     FR 1.3.1
        ├── staff-tiers.jsp       FR 1.3.2
        ├── staff-trainers.jsp    FR 1.3.3
        ├── staff-classes.jsp     FR 1.3.4
        ├── logout.jsp
        ├── css/, assets/img/
        └── WEB-INF/
            ├── .env.example      template for DB settings (copy to .env)
            ├── jspf/common.jspf  DB connection and shared helpers
            ├── jspf/topbar.jspf  navigation bar
            └── lib/              MySQL Connector/J
```
