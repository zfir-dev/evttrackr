/**
 * Generates and normalises EvtTrackr ticket codes.
 *
 * A code is 16 random hex characters from Crypto.generateAesKey (64 bits of
 * entropy), shown in groups of four, for example 3F9A-0C21-B7E4-58D0. The
 * code is the secret that opens the public ticket page, so it must stay
 * unguessable.
 */
public inherited sharing class EvtTicketCodes {
  private static final Pattern COMPACT_CODE = Pattern.compile('^[0-9A-F]{16}$');

  /** Codes handed out before random ones, so tests can force collisions. */
  @TestVisible
  private static List<String> forcedCodes;

  public static String generate() {
    if (forcedCodes != null && !forcedCodes.isEmpty()) {
      return forcedCodes.remove(0);
    }
    String hex = EncodingUtil.convertToHex(Crypto.generateAesKey(128))
      .toUpperCase();
    return format(hex.substring(0, 16));
  }

  /**
   * Returns the canonical form of a code typed or scanned by a person
   * (case, spaces and dashes are ignored), or null when it is not a code.
   */
  public static String normalize(String raw) {
    if (String.isBlank(raw)) {
      return null;
    }
    String compact = raw.trim().toUpperCase().replaceAll('[\\s-]', '');
    if (!COMPACT_CODE.matcher(compact).matches()) {
      return null;
    }
    return format(compact);
  }

  private static String format(String compact) {
    return compact.substring(0, 4) +
      '-' +
      compact.substring(4, 8) +
      '-' +
      compact.substring(8, 12) +
      '-' +
      compact.substring(12, 16);
  }
}
