
package fittrack.dao;

import fittrack.model.MembershipTier;

import java.math.BigDecimal;
import java.sql.*;
import java.util.ArrayList;
import java.util.List;

// All SQL for the MembershipTier table.
// Runs on the caller's Connection.
public class MembershipTierDAO {

    private static final String COLUMNS =
            "TierId, TierName, TierLevel, Fee, Description";

    private final Connection con;

    public MembershipTierDAO(Connection con) {
        this.con = con;
    }

    // Retrieve every membership tier.
    // Used by membership.jsp and staff tier management.
    public List<MembershipTier> findAll() throws SQLException {
        List<MembershipTier> list = new ArrayList<>();

        String sql = "SELECT " + COLUMNS
                   + " FROM MembershipTier"
                   + " ORDER BY TierLevel, Fee, TierName";

        try (PreparedStatement ps = con.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {

            while (rs.next()) {
                list.add(map(rs));
            }
        }

        return list;
    }

    // Retrieve a membership tier by ID.
    // Returns null if the tier does not exist.
    public MembershipTier findById(int tierId) throws SQLException {

        String sql = "SELECT " + COLUMNS
                   + " FROM MembershipTier WHERE TierId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setInt(1, tierId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next() ? map(rs) : null;
            }
        }
    }

    // Check whether a tier name already exists.
    // Case-insensitive and ignores leading/trailing spaces.
    public boolean existsByName(String tierName)
            throws SQLException {

        return existsByName(tierName, 0);
    }

    // excludeTierId allows a tier to keep its own name
    // during an update without triggering a duplicate error.
    public boolean existsByName(String tierName, int excludeTierId)
            throws SQLException {

        String sql =
                "SELECT 1 FROM MembershipTier "
              + "WHERE LOWER(TRIM(TierName)) = LOWER(?) "
              + "AND TierId <> ? LIMIT 1";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setString(1, tierName.trim());
            ps.setInt(2, excludeTierId);

            try (ResultSet rs = ps.executeQuery()) {
                return rs.next();
            }
        }
    }

    // FR 1.3.2: Create a new membership tier.
    // Returns the ID of the newly created tier.
    public int create(MembershipTier tier) throws SQLException {

        validate(tier);

        if (existsByName(tier.getTierName())) {
            throw new SQLException(
                    "A membership tier with this name already exists.");
        }

        String sql =
                "INSERT INTO MembershipTier "
              + "(TierName, TierLevel, Fee, Description) "
              + "VALUES (?, ?, ?, ?)";

        try (PreparedStatement ps = con.prepareStatement(
                sql, Statement.RETURN_GENERATED_KEYS)) {

            ps.setString(1, tier.getTierName().trim());
            ps.setInt(2, tier.getTierLevel());
            ps.setBigDecimal(3, tier.getFee());
            ps.setString(4, tier.getDescription());

            int rows = ps.executeUpdate();

            if (rows != 1) {
                throw new SQLException(
                        "Failed to create membership tier.");
            }

            try (ResultSet keys = ps.getGeneratedKeys()) {

                if (keys.next()) {
                    int newTierId = keys.getInt(1);
                    tier.setTierId(newTierId);
                    return newTierId;
                }
            }

            throw new SQLException(
                    "Membership tier created, but no ID was returned.");
        }
    }

    // FR 1.3.2: Update an existing membership tier.
    // Returns true if one row was updated.
    public boolean update(MembershipTier tier) throws SQLException {

        validate(tier);

        if (tier.getTierId() <= 0) {
            throw new IllegalArgumentException(
                    "A valid tier ID is required.");
        }

        if (existsByName(tier.getTierName(), tier.getTierId())) {
            throw new SQLException(
                    "A membership tier with this name already exists.");
        }

        String sql =
                "UPDATE MembershipTier "
              + "SET TierName = ?, "
              + "TierLevel = ?, "
              + "Fee = ?, "
              + "Description = ? "
              + "WHERE TierId = ?";

        try (PreparedStatement ps = con.prepareStatement(sql)) {

            ps.setString(1, tier.getTierName().trim());
            ps.setInt(2, tier.getTierLevel());
            ps.setBigDecimal(3, tier.getFee());
            ps.setString(4, tier.getDescription());
            ps.setInt(5, tier.getTierId());

            return ps.executeUpdate() == 1;
        }
    }

    // Validate values before INSERT or UPDATE.
    private static void validate(MembershipTier tier) {

        if (tier == null) {
            throw new IllegalArgumentException(
                    "Membership tier is required.");
        }

        if (tier.getTierName() == null
                || tier.getTierName().trim().isEmpty()) {
            throw new IllegalArgumentException(
                    "Membership tier name is required.");
        }

        if (tier.getTierLevel() < 1) {
            throw new IllegalArgumentException(
                    "Tier level must be greater than zero.");
        }

        BigDecimal fee = tier.getFee();

        if (fee == null || fee.compareTo(BigDecimal.ZERO) < 0) {
            throw new IllegalArgumentException(
                    "Membership fee cannot be negative.");
        }
    }

    // Convert a database row into a MembershipTier object.
    private static MembershipTier map(ResultSet rs) throws SQLException {

        MembershipTier tier = new MembershipTier();

        tier.setTierId(rs.getInt("TierId"));
        tier.setTierName(rs.getString("TierName"));
        tier.setTierLevel(rs.getInt("TierLevel"));
        tier.setFee(rs.getBigDecimal("Fee"));
        tier.setDescription(rs.getString("Description"));

        return tier;
    }
}
