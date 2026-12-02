
package fittrack.dao;

import fittrack.model.UserAccount;

import java.sql.*;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;

/**
 * Database operations for UserAccount.
 *
 * All methods use the caller's Connection.
 * Transactions are managed by the caller.
 */
public class UserAccountDAO {

    private static final String COLUMNS =
        "UserId, Email, PasswordHash, Role, Name, Phone, "
        + "DateOfBirth, CreatedAt, IsActive";

    private final Connection con;

    public UserAccountDAO(Connection con) {
        this.con = con;
    }

    // Find a user account by email.
    public UserAccount findByEmail(String email)
            throws SQLException {

        String sql =
            "SELECT " + COLUMNS
            + " FROM UserAccount WHERE Email = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, email);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? map(rs) : null;
            }
        }
    }

    // Find an account by ID.
    public UserAccount findById(int userId)
            throws SQLException {

        String sql =
            "SELECT " + COLUMNS
            + " FROM UserAccount WHERE UserId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? map(rs) : null;
            }
        }
    }

    // Check whether an email address is already registered.
    public boolean emailExists(String email)
            throws SQLException {

        String sql =
            "SELECT 1 FROM UserAccount WHERE Email = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, email);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }

    // Insert a new user account.
    // PasswordHash must already contain a hashed password.
    public int insert(UserAccount u) throws SQLException {

        String sql =
            "INSERT INTO UserAccount "
            + "(Email, PasswordHash, Role, Name, Phone, "
            + "DateOfBirth, IsActive) "
            + "VALUES (?, ?, ?, ?, ?, ?, ?)";

        try (PreparedStatement ps = con.prepareStatement(
                sql, Statement.RETURN_GENERATED_KEYS)) {

            ps.setString(1, u.getEmail());
            ps.setString(2, u.getPasswordHash());
            ps.setString(3, u.getRole());
            ps.setString(4, u.getName());
            ps.setString(5, u.getPhone());
            ps.setObject(6, u.getDateOfBirth());
            ps.setBoolean(7, u.isActive());

            ps.executeUpdate();

            try (ResultSet keys = ps.getGeneratedKeys()) {
                if (keys.next()) {
                    int newId = keys.getInt(1);
                    u.setUserId(newId);
                    return newId;
                }
            }
        }

        throw new SQLException(
            "Account created, but no UserId was returned."
        );
    }

    // Existing profile update functionality.
    public void updateContact(
            int userId,
            String name,
            String phone) throws SQLException {

        String sql =
            "UPDATE UserAccount "
            + "SET Name = ?, Phone = ? "
            + "WHERE UserId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, name);
            ps.setString(2, phone);
            ps.setInt(3, userId);
            ps.executeUpdate();
        }
    }

    // ==========================================
    // STAFF MEMBER MANAGEMENT
    // ==========================================

    /**
     * Find all registered member accounts.
     * Includes active and deactivated members.
     */
    public List<UserAccount> findAllMembers()
            throws SQLException {

        List<UserAccount> members = new ArrayList<>();

        String sql =
            "SELECT UserId, Email, Name, Phone, "
            + "DateOfBirth, CreatedAt, IsActive "
            + "FROM UserAccount "
            + "WHERE Role = 'MEMBER' "
            + "ORDER BY Name, UserId";

        try (PreparedStatement ps = con.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {

            while (rs.next()) {
                members.add(mapMember(rs));
            }
        }

        return members;
    }

    /**
     * Find one member account for staff editing.
     */
    public UserAccount findMemberById(int memberId)
            throws SQLException {

        String sql =
            "SELECT UserId, Email, Name, Phone, "
            + "DateOfBirth, CreatedAt, IsActive "
            + "FROM UserAccount "
            + "WHERE UserId = ? AND Role = 'MEMBER'";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, memberId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? mapMember(rs) : null;
            }
        }
    }

    /**
     * Update member contact information.
     */
    public boolean updateMemberForStaff(
            int memberId,
            String name,
            String email,
            String phone) throws SQLException {

        String sql =
            "UPDATE UserAccount "
            + "SET Name = ?, Email = ?, Phone = ? "
            + "WHERE UserId = ? AND Role = 'MEMBER'";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setString(1, name);
            ps.setString(2, email);
            ps.setString(3, phone);
            ps.setInt(4, memberId);

            return ps.executeUpdate() > 0;
        }
    }

    // ==========================================
    // ACCOUNT DEACTIVATION
    // ==========================================

    /**
     * Activate or deactivate a MEMBER account.
     *
     * Only accounts with Role = MEMBER can be changed
     * through this method.
     *
     * No user, membership, booking, payment, or
     * attendance record is deleted.
     *
     * Returns true if the status changed.
     */
    public boolean updateMemberActiveStatus(
            int memberId,
            boolean active) throws SQLException {

        if (memberId <= 0) {
            throw new IllegalArgumentException(
                "Invalid member ID."
            );
        }

        String sql =
            "UPDATE UserAccount "
            + "SET IsActive = ? "
            + "WHERE UserId = ? "
            + "AND Role = 'MEMBER' "
            + "AND IsActive <> ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setBoolean(1, active);
            ps.setInt(2, memberId);
            ps.setBoolean(3, active);

            return ps.executeUpdate() > 0;
        }
    }

    /**
     * Check whether an account exists and is active.
     *
     * Used by authentication/session validation.
     */
    public boolean isAccountActive(int userId)
            throws SQLException {

        String sql =
            "SELECT IsActive "
            + "FROM UserAccount "
            + "WHERE UserId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {
            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() && rs.getBoolean("IsActive");
            }
        }
    }

    // ==========================================
    // STAFF TRAINER MANAGEMENT
    // ==========================================

    /**
     * Update a trainer's account information.
     *
     * Only accounts with Role = TRAINER can be updated.
     *
     * Password is handled separately to allow
     * optional password changes.
     */
    public boolean updateTrainerForStaff(
            int trainerId,
            String name,
            String email,
            String phone,
            LocalDate dateOfBirth) throws SQLException {

        String sql =
            "UPDATE UserAccount "
            + "SET Name = ?, Email = ?, Phone = ?, "
            + "DateOfBirth = ? "
            + "WHERE UserId = ? AND Role = 'TRAINER'";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setString(1, name);
            ps.setString(2, email);
            ps.setString(3, phone);
            ps.setObject(4, dateOfBirth);
            ps.setInt(5, trainerId);

            return ps.executeUpdate() > 0;
        }
    }

    /**
     * Change a trainer's password.
     *
     * The password must already be hashed before
     * calling this method.
     *
     * Never store a plaintext password.
     */
    public boolean updateTrainerPassword(
            int trainerId,
            String passwordHash) throws SQLException {

        if (passwordHash == null || passwordHash.isEmpty()) {
            throw new IllegalArgumentException(
                "Password hash cannot be empty."
            );
        }

        String sql =
            "UPDATE UserAccount "
            + "SET PasswordHash = ? "
            + "WHERE UserId = ? AND Role = 'TRAINER'";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setString(1, passwordHash);
            ps.setInt(2, trainerId);

            return ps.executeUpdate() > 0;
        }
    }

    // ==========================================
    // DATABASE RESULT MAPPING
    // ==========================================

    private static UserAccount mapMember(ResultSet rs)
            throws SQLException {

        UserAccount u = new UserAccount();

        u.setUserId(rs.getInt("UserId"));
        u.setEmail(rs.getString("Email"));
        u.setRole("MEMBER");
        u.setName(rs.getString("Name"));
        u.setPhone(rs.getString("Phone"));
        u.setDateOfBirth(
            rs.getObject("DateOfBirth", LocalDate.class)
        );
        u.setCreatedAt(
            rs.getObject("CreatedAt", LocalDateTime.class)
        );
        u.setActive(rs.getBoolean("IsActive"));

        return u;
    }

    private static UserAccount map(ResultSet rs)
            throws SQLException {

        UserAccount u = new UserAccount();

        u.setUserId(rs.getInt("UserId"));
        u.setEmail(rs.getString("Email"));
        u.setPasswordHash(rs.getString("PasswordHash"));
        u.setRole(rs.getString("Role"));
        u.setName(rs.getString("Name"));
        u.setPhone(rs.getString("Phone"));
        u.setDateOfBirth(
            rs.getObject("DateOfBirth", LocalDate.class)
        );
        u.setCreatedAt(
            rs.getObject("CreatedAt", LocalDateTime.class)
        );
        u.setActive(rs.getBoolean("IsActive"));

        return u;
    }
}
