
package fittrack.dao;

import fittrack.model.Trainer;

import java.sql.*;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.List;

/**
 * Database operations for the Trainer table.
 *
 * Uses the caller's Connection so multiple database
 * operations can participate in one transaction.
 */
public class TrainerDAO {

    private final Connection con;

    public TrainerDAO(Connection con) {
        this.con = con;
    }

    /**
     * Existing method.
     * Returns every trainer with their name.
     * Used by the schedule filter.
     */
    public List<Trainer> findAll() throws SQLException {

        List<Trainer> list = new ArrayList<>();

        try (PreparedStatement ps = con.prepareStatement(
                "SELECT t.UserId, u.Name FROM Trainer t "
              + "JOIN UserAccount u ON u.UserId = t.UserId "
              + "ORDER BY u.Name");
             ResultSet rs = ps.executeQuery()) {

            while (rs.next()) {
                list.add(new Trainer(
                        rs.getInt("UserId"),
                        rs.getString("Name")
                ));
            }
        }

        return list;
    }

    /**
     * Returns all trainers with their complete profiles.
     * Used by the staff management page.
     */
    public List<Trainer> findAllProfiles() throws SQLException {

        List<Trainer> list = new ArrayList<>();

        String sql =
                "SELECT t.UserId, u.Name, u.Email, u.Phone, "
              + "u.DateOfBirth, t.Bio, t.HireDate, t.AddedBy "
              + "FROM Trainer t "
              + "JOIN UserAccount u ON u.UserId = t.UserId "
              + "ORDER BY u.Name";

        try (PreparedStatement ps = con.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {

            while (rs.next()) {
                list.add(mapTrainer(rs));
            }
        }

        return list;
    }

    /**
     * Find a trainer's complete profile by UserId.
     * Returns null if the trainer does not exist.
     */
    public Trainer findById(int userId) throws SQLException {

        String sql =
                "SELECT t.UserId, u.Name, u.Email, u.Phone, "
              + "u.DateOfBirth, t.Bio, t.HireDate, t.AddedBy "
              + "FROM Trainer t "
              + "JOIN UserAccount u ON u.UserId = t.UserId "
              + "WHERE t.UserId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setInt(1, userId);

            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    return mapTrainer(rs);
                }
            }
        }

        return null;
    }

    /**
     * Inserts the Trainer record for a newly created
     * UserAccount.
     *
     * The caller must create the UserAccount first,
     * then pass its generated UserId.
     */
    public void insert(int userId, String bio,
                       LocalDate hireDate, int addedBy)
            throws SQLException {

        String sql =
                "INSERT INTO Trainer "
              + "(UserId, Bio, HireDate, AddedBy) "
              + "VALUES (?, ?, ?, ?)";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setInt(1, userId);
            ps.setString(2, bio);

            if (hireDate == null) {
                ps.setNull(3, Types.DATE);
            } else {
                ps.setDate(3, Date.valueOf(hireDate));
            }

            ps.setInt(4, addedBy);

            ps.executeUpdate();
        }
    }

    /**
     * Updates an existing trainer's biography and
     * hire date.
     *
     * UserAccount fields are updated separately
     * through UserAccountDAO.
     *
     * AddedBy is preserved.
     */
    public boolean update(int userId, String bio,
                          LocalDate hireDate)
            throws SQLException {

        String sql =
                "UPDATE Trainer "
              + "SET Bio = ?, HireDate = ? "
              + "WHERE UserId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setString(1, bio);

            if (hireDate == null) {
                ps.setNull(2, Types.DATE);
            } else {
                ps.setDate(2, Date.valueOf(hireDate));
            }

            ps.setInt(3, userId);

            return ps.executeUpdate() > 0;
        }
    }

    /**
     * Converts a database ResultSet row into
     * a complete Trainer model.
     */
    private Trainer mapTrainer(ResultSet rs)
            throws SQLException {

        Date dobDate = rs.getDate("DateOfBirth");
        Date hireDate = rs.getDate("HireDate");

        LocalDate dob = dobDate == null
                ? null : dobDate.toLocalDate();

        LocalDate hire = hireDate == null
                ? null : hireDate.toLocalDate();

        int addedByValue = rs.getInt("AddedBy");

        Integer addedBy = rs.wasNull()
                ? null : addedByValue;

        return new Trainer(
                rs.getInt("UserId"),
                rs.getString("Name"),
                rs.getString("Email"),
                rs.getString("Phone"),
                dob,
                rs.getString("Bio"),
                hire,
                addedBy
        );
    }
}
