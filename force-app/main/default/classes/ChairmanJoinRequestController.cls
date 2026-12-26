public without sharing class ChairmanJoinRequestController {
    private static final Integer MAX_ROWS = 200;

    public class GroupOption {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupStatus { get; set; }
    }

    public class RequestRow {
        @AuraEnabled public Id requestId { get; set; }
        @AuraEnabled public String requestNumber { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public Id memberId { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String memberEmail { get; set; }
        @AuraEnabled public String requestMessage { get; set; }
        @AuraEnabled public Datetime submittedAt { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static List<GroupOption> getMyChairmanGroups() {
        if (!FeatureManagement.checkPermission('Adashe_Chairman_Dashboard')) {
            throw handled('Chairman dashboard permission is required.');
        }
        List<GroupOption> result = new List<GroupOption>();
        for (Savings_Group__c groupRecord : [
            SELECT Id, Name, Status__c
            FROM Savings_Group__c
            WHERE Admin__c = :UserInfo.getUserId()
            WITH SYSTEM_MODE
            ORDER BY Name
            LIMIT 200
        ]) {
            GroupOption option = new GroupOption();
            option.groupId = groupRecord.Id;
            option.groupName = groupRecord.Name;
            option.groupStatus = groupRecord.Status__c;
            result.add(option);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<RequestRow> getPendingRequests(Id groupId) {
        GroupOperationAuthorization.requireChairmanFinancialAuthority(groupId);
        List<RequestRow> result = new List<RequestRow>();
        for (Group_Join_Request__c requestRecord : [
            SELECT Id, Name, Savings_Group__c, Savings_Group__r.Name,
                   Member__c, Member__r.Name, Member__r.Email__c,
                   Request_Message__c, Submitted_At__c
            FROM Group_Join_Request__c
            WHERE Savings_Group__c = :groupId
              AND Request_Status__c = 'Pending'
            WITH SYSTEM_MODE
            ORDER BY Submitted_At__c ASC
            LIMIT :MAX_ROWS
        ]) {
            RequestRow row = new RequestRow();
            row.requestId = requestRecord.Id;
            row.requestNumber = requestRecord.Name;
            row.groupId = requestRecord.Savings_Group__c;
            row.groupName = requestRecord.Savings_Group__r.Name;
            row.memberId = requestRecord.Member__c;
            row.memberName = requestRecord.Member__r.Name;
            row.memberEmail = requestRecord.Member__r.Email__c;
            row.requestMessage = requestRecord.Request_Message__c;
            row.submittedAt = requestRecord.Submitted_At__c;
            result.add(row);
        }
        return result;
    }

    @AuraEnabled
    public static Id decideJoinRequest(Id requestId, String decision, String decisionNotes) {
        if (requestId == null) throw handled('A join request is required.');
        if (decision != 'Approved' && decision != 'Rejected') {
            throw handled('Choose either approval or rejection.');
        }
        if (decisionNotes != null && decisionNotes.length() > 1000) {
            throw handled('Decision notes must be 1,000 characters or fewer.');
        }

        Group_Join_Request__c requestRecord;
        try {
            requestRecord = [
                SELECT Id, Member__c, Savings_Group__c, Request_Status__c,
                       Request_Key__c, Savings_Group__r.Status__c
                FROM Group_Join_Request__c
                WHERE Id = :requestId
                WITH SYSTEM_MODE
                LIMIT 1
                FOR UPDATE
            ];
        } catch (QueryException missingRequest) {
            throw handled('This join request is unavailable.');
        }

        GroupOperationAuthorization.requireChairmanFinancialAuthority(
            requestRecord.Savings_Group__c
        );
        if (requestRecord.Request_Status__c != 'Pending') {
            throw handled('This request has already been decided or withdrawn.');
        }

        if (decision == 'Approved') {
            if (requestRecord.Savings_Group__r.Status__c != 'Active') {
                throw handled('Only active savings groups can accept new members.');
            }
            List<Membership__c> existingMemberships = [
                SELECT Id, Status__c
                FROM Membership__c
                WHERE Member__c = :requestRecord.Member__c
                  AND Savings_Group__c = :requestRecord.Savings_Group__c
                WITH SYSTEM_MODE
                LIMIT 1
                FOR UPDATE
            ];
            if (!existingMemberships.isEmpty()) {
                throw handled('A membership record already exists for this member and group. Resolve it before approving this request.');
            }

            Membership__c newMembership = new Membership__c(
                Member__c = requestRecord.Member__c,
                Savings_Group__c = requestRecord.Savings_Group__c,
                Status__c = 'Active',
                Join_Date__c = Date.today()
            );
            Database.SaveResult membershipSave = Database.insert(
                newMembership, AccessLevel.SYSTEM_MODE
            );
            if (!membershipSave.isSuccess()) {
                throw handled('Membership creation failed. The join request has not been approved.');
            }
        }

        requestRecord.Request_Status__c = decision;
        requestRecord.Request_Key__c = null;
        requestRecord.Decision_At__c = System.now();
        requestRecord.Decision_By__c = UserInfo.getUserId();
        requestRecord.Decision_Notes__c =
            String.isBlank(decisionNotes) ? null : decisionNotes.trim();
        Database.SaveResult requestSave = Database.update(
            requestRecord, AccessLevel.SYSTEM_MODE
        );
        if (!requestSave.isSuccess()) {
            throw handled('The request decision could not be saved.');
        }
        return requestRecord.Id;
    }

    private static AuraHandledException handled(String message) {
        return new AuraHandledException(message);
    }
}