public with sharing class StaffGroupOnboardingController {
    private static final Integer MAX_IMPORT_ROWS = 40;

    public class PreviewRow {
        @AuraEnabled public Integer rowNumber;
        @AuraEnabled public String firstName;
        @AuraEnabled public String lastName;
        @AuraEnabled public String email;
        @AuraEnabled public String phone;
        @AuraEnabled public String outcome;
        @AuraEnabled public String message;
        @AuraEnabled public Boolean valid;
    }

    public class ImportResult {
        @AuraEnabled public Id groupId;
        @AuraEnabled public Integer membershipsCreated;
        @AuraEnabled public Integer membersCreated;
        @AuraEnabled public Integer invitationsQueued;
        @AuraEnabled public Integer rowsRejected;
    }

    @AuraEnabled
    public static Id createGroup(String groupName, String description, String groupType,
        Decimal contributionAmount, String frequency, Id chairmanId) {
        requireStaff();
        if (String.isBlank(groupName) || String.isBlank(groupType) || contributionAmount == null ||
            contributionAmount <= 0 || String.isBlank(frequency) || chairmanId == null) {
            throw handled('Enter the group name, type, positive contribution, frequency and chairman.');
        }
        if (!new Set<String>{'Fixed Savings','Savings With Interest','Rotating'}.contains(groupType) ||
            !new Set<String>{'Weekly','Monthly'}.contains(frequency)) {
            throw handled('Choose a supported group type and contribution frequency.');
        }
        List<User> chairmen = [SELECT Id, IsActive FROM User WHERE Id = :chairmanId WITH USER_MODE LIMIT 1];
        if (chairmen.isEmpty() || !chairmen[0].IsActive) throw handled('Choose an active Salesforce user as group chairman.');
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = groupName.trim(), Description__c = description,
            Group_Type__c = groupType, Contribution_Amount__c = contributionAmount,
            Frequency__c = frequency, Admin__c = chairmanId, Status__c = 'Inactive'
        );
        Savepoint sp = Database.setSavepoint();
        try {
            insert as user groupRecord;
            insert as system new Group_Onboarding_Audit__c(
                Savings_Group__c = groupRecord.Id, Requested_By__c = UserInfo.getUserId(),
                Members_Created__c = 0, Memberships_Created__c = 0,
                Invitations_Queued__c = 0, Rows_Rejected__c = 0
            );
        } catch (DmlException ex) {
            Database.rollback(sp);
            throw handled('The group could not be created. Check your group permissions and entered values.');
        }
        return groupRecord.Id;
    }

    @AuraEnabled
    public static List<PreviewRow> previewCsv(Id groupId, String csvText) {
        requireStaff();
        requireGroupAccess(groupId);
        List<List<String>> records = parseCsv(csvText);
        if (records.size() < 2) throw handled('Upload a CSV with a header and at least one member row.');
        Map<String,Integer> columns = headerIndexes(records[0]);
        if (!columns.containsKey('firstname') || !columns.containsKey('lastname') || !columns.containsKey('email')) {
            throw handled('CSV headers must include First Name, Last Name and Email. Phone is optional.');
        }
        if (records.size() - 1 > MAX_IMPORT_ROWS) throw handled('Import up to 40 members at a time.');
        Set<String> emails = new Set<String>();
        List<PreviewRow> results = new List<PreviewRow>();
        Set<String> seen = new Set<String>();
        for (Integer i = 1; i < records.size(); i++) {
            List<String> cells = records[i];
            PreviewRow row = new PreviewRow(); row.rowNumber = i + 1;
            row.firstName = cell(cells, columns.get('firstname'));
            row.lastName = cell(cells, columns.get('lastname'));
            row.email = cell(cells, columns.get('email')).trim().toLowerCase();
            row.phone = columns.containsKey('phone') ? cell(cells, columns.get('phone')).trim() : null;
            row.valid = true; row.outcome = 'New member';
            if (String.isBlank(row.firstName) || String.isBlank(row.lastName) || !validEmail(row.email)) {
                row.valid = false; row.outcome = 'Invalid'; row.message = 'First name, last name and a valid email are required.';
            } else if (seen.contains(row.email)) {
                row.valid = false; row.outcome = 'Duplicate CSV row'; row.message = 'This email appears more than once in the file.';
            } else {
                seen.add(row.email); emails.add(row.email);
            }
            results.add(row);
        }
        Map<String, List<Member__c>> existingByEmail = new Map<String, List<Member__c>>();
        // The dedicated matcher checks the staff permission and reads only the fields needed to deduplicate.
        for (Member__c member : MemberOnboardingMatchService.findByEmails(emails)) {
            String key = member.Email__c == null ? null : member.Email__c.trim().toLowerCase();
            if (key != null) {
                if (!existingByEmail.containsKey(key)) existingByEmail.put(key, new List<Member__c>());
                existingByEmail.get(key).add(member);
            }
        }
        Set<Id> groupMembers = new Set<Id>();
        for (Membership__c membership : [SELECT Member__c FROM Membership__c
            WHERE Savings_Group__c = :groupId WITH USER_MODE]) groupMembers.add(membership.Member__c);
        for (PreviewRow row : results) {
            if (!row.valid || !existingByEmail.containsKey(row.email)) continue;
            if (existingByEmail.get(row.email).size() > 1) {
                row.valid = false; row.outcome = 'Duplicate member records';
                row.message = 'More than one Adashe member record uses this email. Staff must resolve the existing duplicate first.';
                continue;
            }
            Member__c member = existingByEmail.get(row.email)[0];
            if (groupMembers.contains(member.Id)) {
                row.valid = false; row.outcome = 'Already in group'; row.message = 'This member already has a membership in the group.';
            } else if (member.User__c != null) {
                row.outcome = 'Existing member'; row.message = 'Existing member record will be reused; no new invitation is needed.';
            } else {
                row.outcome = 'Existing member'; row.message = 'Existing member record will be reused and invited.';
            }
        }
        return results;
    }

    @AuraEnabled
    public static ImportResult importCsv(Id groupId, String csvText) {
        requireStaff(); requireGroupAccess(groupId);
        Savepoint sp = Database.setSavepoint();
        List<PreviewRow> rows = previewCsv(groupId, csvText);
        List<Member__c> newMembers = new List<Member__c>();
        Map<String, Member__c> membersByEmail = new Map<String, Member__c>();
        Set<String> emails = new Set<String>();
        for (PreviewRow row : rows) if (row.valid) emails.add(row.email);
        for (Member__c member : MemberOnboardingMatchService.findByEmails(emails)) {
            if (member.Email__c != null) membersByEmail.put(member.Email__c.trim().toLowerCase(), member);
        }
        for (PreviewRow row : rows) if (row.valid && !membersByEmail.containsKey(row.email)) {
            Member__c member = new Member__c(Name = row.firstName + ' ' + row.lastName,
                Email__c = row.email, Phone__c = row.phone);
            newMembers.add(member); membersByEmail.put(row.email, member);
        }
        try {
            if (!newMembers.isEmpty()) insert as user newMembers;
            List<Membership__c> memberships = new List<Membership__c>();
            for (PreviewRow row : rows) if (row.valid) memberships.add(new Membership__c(
                Savings_Group__c = groupId, Member__c = membersByEmail.get(row.email).Id,
                Join_Date__c = Date.today(), Status__c = 'Active'
            ));
            if (!memberships.isEmpty()) insert as user memberships;
            ImportResult result = new ImportResult(); result.groupId = groupId;
            result.membershipsCreated = memberships.size(); result.membersCreated = newMembers.size();
            result.invitationsQueued = 0; result.rowsRejected = rows.size() - memberships.size();
            for (PreviewRow row : rows) {
                Member__c member = membersByEmail.get(row.email);
                if (row.valid && member != null && member.User__c == null) {
                    AdasheMemberInvitationService.inviteMemberForGroup(member.Id, groupId);
                    result.invitationsQueued++;
                }
            }
            insert as system new Group_Onboarding_Audit__c(
                Savings_Group__c = groupId, Requested_By__c = UserInfo.getUserId(),
                Members_Created__c = result.membersCreated, Memberships_Created__c = result.membershipsCreated,
                Invitations_Queued__c = result.invitationsQueued, Rows_Rejected__c = result.rowsRejected
            );
            return result;
        } catch (Exception ex) {
            Database.rollback(sp);
            if (ex instanceof AuraHandledException) throw (AuraHandledException)ex;
            throw handled('The import could not be completed. Changes were rolled back; verify staff permissions, duplicate emails and invitation setup.');
        }
    }

    private static void requireStaff() {
        if (!FeatureManagement.checkPermission('Adashe_Member_Onboarding') &&
            !FeatureManagement.checkPermission('Adashe_Platform_Admin')) throw handled('You are not authorized to onboard group members.');
    }
    private static void requireGroupAccess(Id groupId) {
        if (groupId == null) {
            throw handled('Save a group before importing members.');
        }

        // Narrow system-mode lookup for explicit business authorization.
        // This does not grant general access to the group or related records.
        List<Savings_Group__c> groups = [
            SELECT Id, Admin__c, Platform_Administrator__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (groups.isEmpty()) {
            throw handled('The selected group is unavailable.');
        }

        Boolean isPlatformAdmin =
            FeatureManagement.checkPermission('Adashe_Platform_Admin')
            && groups[0].Platform_Administrator__c == UserInfo.getUserId();

        Boolean isAssignedChairman =
            FeatureManagement.checkPermission('Adashe_Member_Onboarding')
            && groups[0].Admin__c == UserInfo.getUserId();

        if (!isPlatformAdmin && !isAssignedChairman) {
            throw handled('You are not authorized to manage onboarding for this group.');
        }
    }
    private static AuraHandledException handled(String message) { return new AuraHandledException(message); }
    private static Boolean validEmail(String email) {
        return !String.isBlank(email) && Pattern.matches('(?i)^[A-Z0-9._%+\\-]+@[A-Z0-9.\\-]+\\.[A-Z]{2,}$', email);
    }
    private static String cell(List<String> cells, Integer index) { return index != null && index < cells.size() ? cells[index].trim() : ''; }
    private static Map<String,Integer> headerIndexes(List<String> headers) {
        Map<String,Integer> result = new Map<String,Integer>();
        for (Integer i = 0; i < headers.size(); i++) {
            String key = headers[i].trim().replaceAll('[^A-Za-z]', '').toLowerCase();
            if (key == 'firstname' || key == 'lastname' || key == 'email' || key == 'phone') result.put(key, i);
        }
        return result;
    }
    @TestVisible private static List<List<String>> parseCsv(String input) {
        if (String.isBlank(input) || input.length() > 100000) throw handled('The CSV is empty or exceeds the 100 KB import limit.');
        List<List<String>> rows = new List<List<String>>(); List<String> row = new List<String>(); String value = '';
        Boolean quoted = false;
        for (Integer i = 0; i < input.length(); i++) {
            String c = input.substring(i, i + 1);
            if (quoted) {
                if (c == '"' && i + 1 < input.length() && input.substring(i + 1, i + 2) == '"') { value += '"'; i++; }
                else if (c == '"') quoted = false;
                else value += c;
            } else if (c == '"' && value == '') quoted = true;
            else if (c == ',') { row.add(value); value = ''; }
            else if (c == '\n' || c == '\r') {
                row.add(value); value = '';
                if (!(row.size() == 1 && String.isBlank(row[0]))) rows.add(row);
                row = new List<String>();
                if (c == '\r' && i + 1 < input.length() && input.substring(i + 1, i + 2) == '\n') i++;
            } else value += c;
        }
        if (quoted) throw handled('The CSV contains an unclosed quoted value.');
        if (value != '' || !row.isEmpty()) { row.add(value); rows.add(row); }
        return rows;
    }
}
