public without sharing class MemberGroupDiscoveryController {
    private static final Integer DEFAULT_PAGE_SIZE = 12;
    private static final Integer MAX_PAGE_SIZE = 50;
    private static final Integer MAX_GROUP_SCAN = 2000;

    public class GroupCard {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String description { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
    }

    public class GroupPage {
        @AuraEnabled public List<GroupCard> groups { get; set; }
        @AuraEnabled public Integer totalCount { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
        @AuraEnabled public Boolean hasMore { get; set; }
    }

    public class JoinRequestRow {
        @AuraEnabled public Id requestId { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String requestNumber { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public String message { get; set; }
        @AuraEnabled public Datetime submittedAt { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static GroupPage getDiscoverableGroups(String searchTerm, Integer pageNumber, Integer pageSize) {
        Member__c member = getCurrentMember();
        Integer safePage = pageNumber == null || pageNumber < 1 ? 1 : pageNumber;
        Integer safeSize = pageSize == null || pageSize < 1
            ? DEFAULT_PAGE_SIZE : Math.min(pageSize, MAX_PAGE_SIZE);
        String normalizedSearch = String.isBlank(searchTerm) ? null : searchTerm.trim();

        Set<Id> unavailableGroupIds = new Set<Id>();
        for (Membership__c membership : [
            SELECT Savings_Group__c
            FROM Membership__c
            WHERE Member__c = :member.Id AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ]) {
            unavailableGroupIds.add(membership.Savings_Group__c);
        }
        for (Group_Join_Request__c requestRecord : [
            SELECT Savings_Group__c
            FROM Group_Join_Request__c
            WHERE Member__c = :member.Id AND Request_Status__c = 'Pending'
            WITH SYSTEM_MODE
        ]) {
            unavailableGroupIds.add(requestRecord.Savings_Group__c);
        }

        List<Savings_Group__c> candidates = [
            SELECT Id, Name, Description__c, Group_Type__c,
                   Contribution_Amount__c, Frequency__c
            FROM Savings_Group__c
            WHERE Status__c = 'Active'
            WITH SYSTEM_MODE
            ORDER BY Name
            LIMIT :MAX_GROUP_SCAN
        ];

        List<GroupCard> visibleGroups = new List<GroupCard>();
        for (Savings_Group__c groupRecord : candidates) {
            if (unavailableGroupIds.contains(groupRecord.Id)) continue;
            if (normalizedSearch != null) {
                Boolean nameMatches = groupRecord.Name != null
                    && groupRecord.Name.toLowerCase().contains(normalizedSearch.toLowerCase());
                Boolean descriptionMatches = groupRecord.Description__c != null
                    && groupRecord.Description__c.toLowerCase().contains(normalizedSearch.toLowerCase());
                if (!nameMatches && !descriptionMatches) continue;
            }
            GroupCard card = new GroupCard();
            card.groupId = groupRecord.Id;
            card.groupName = groupRecord.Name;
            card.description = groupRecord.Description__c;
            card.groupType = groupRecord.Group_Type__c;
            card.contributionAmount = groupRecord.Contribution_Amount__c;
            card.frequency = groupRecord.Frequency__c;
            visibleGroups.add(card);
        }

        GroupPage result = new GroupPage();
        result.totalCount = visibleGroups.size();
        result.pageNumber = safePage;
        result.pageSize = safeSize;
        result.groups = new List<GroupCard>();
        Integer startIndex = (safePage - 1) * safeSize;
        Integer endIndex = Math.min(startIndex + safeSize, visibleGroups.size());
        for (Integer i = startIndex; i < endIndex; i++) {
            result.groups.add(visibleGroups[i]);
        }
        result.hasMore = endIndex < visibleGroups.size();
        return result;
    }

    @AuraEnabled
    public static Id submitJoinRequest(Id groupId, String requestMessage) {
        if (groupId == null) {
            throw new AuraHandledException('Select a savings group before submitting a request.');
        }
        if (requestMessage != null && requestMessage.length() > 2000) {
            throw new AuraHandledException('Your message must be 2,000 characters or fewer.');
        }

        Member__c member = getCurrentMember();
        List<Savings_Group__c> groups = [
            SELECT Id, Status__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (groups.isEmpty() || groups[0].Status__c != 'Active') {
            throw new AuraHandledException('This savings group is not currently accepting join requests.');
        }

        List<Membership__c> existingMemberships = [
            SELECT Id
            FROM Membership__c
            WHERE Member__c = :member.Id
              AND Savings_Group__c = :groupId
              AND Status__c = 'Active'
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (!existingMemberships.isEmpty()) {
            throw new AuraHandledException('You are already an active member of this savings group.');
        }

        String requestKey = String.valueOf(member.Id) + ':' + String.valueOf(groupId);
        List<Group_Join_Request__c> existingRequests = [
            SELECT Id, Request_Status__c
            FROM Group_Join_Request__c
            WHERE Request_Key__c = :requestKey
            WITH SYSTEM_MODE
            LIMIT 1
            FOR UPDATE
        ];
        if (!existingRequests.isEmpty()) {
            if (existingRequests[0].Request_Status__c == 'Pending') {
                throw new AuraHandledException('You already have a pending request for this savings group.');
            }
            throw new AuraHandledException('A request for this group already exists in your request history.');
        }

        Group_Join_Request__c newRequest = new Group_Join_Request__c(
            Member__c = member.Id,
            Savings_Group__c = groupId,
            Request_Status__c = 'Pending',
            Request_Message__c = String.isBlank(requestMessage) ? null : requestMessage.trim(),
            Submitted_At__c = System.now(),
            Request_Key__c = requestKey
        );
        Database.SaveResult saved = Database.insert(newRequest, AccessLevel.SYSTEM_MODE);
        if (!saved.isSuccess()) {
            for (Database.Error errorRecord : saved.getErrors()) {
                if (errorRecord.getStatusCode() == StatusCode.DUPLICATE_VALUE) {
                    throw new AuraHandledException('A request for this group already exists in your request history.');
                }
            }
            throw new AuraHandledException('Your join request could not be submitted. Please try again.');
        }
        return saved.getId();
    }

    @AuraEnabled(cacheable=true)
    public static List<JoinRequestRow> getMyJoinRequests() {
        Member__c member = getCurrentMember();
        List<JoinRequestRow> result = new List<JoinRequestRow>();
        for (Group_Join_Request__c requestRecord : [
            SELECT Id, Name, Savings_Group__c, Savings_Group__r.Name,
                   Request_Status__c, Request_Message__c, Submitted_At__c
            FROM Group_Join_Request__c
            WHERE Member__c = :member.Id
            WITH SYSTEM_MODE
            ORDER BY Submitted_At__c DESC
            LIMIT 200
        ]) {
            JoinRequestRow row = new JoinRequestRow();
            row.requestId = requestRecord.Id;
            row.groupId = requestRecord.Savings_Group__c;
            row.requestNumber = requestRecord.Name;
            row.groupName = requestRecord.Savings_Group__r.Name;
            row.status = requestRecord.Request_Status__c;
            row.message = requestRecord.Request_Message__c;
            row.submittedAt = requestRecord.Submitted_At__c;
            result.add(row);
        }
        return result;
    }

    private static Member__c getCurrentMember() {
        List<Member__c> members = [
            SELECT Id
            FROM Member__c
            WHERE User__c = :UserInfo.getUserId()
            WITH SYSTEM_MODE
            LIMIT 2
        ];
        if (members.isEmpty()) {
            throw new AuraHandledException(
                'Your Salesforce login is not linked to an Adashe member profile. Contact your group administrator.'
            );
        }
        if (members.size() > 1) {
            throw new AuraHandledException(
                'Your Salesforce login is linked to more than one Adashe member profile. Contact support.'
            );
        }
        return members[0];
    }
}