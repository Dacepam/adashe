/**
 * Read-only chairman reporting. Every group-specific method authorizes the
 * requested group before reading its records. System-mode reads are narrowly
 * scoped to that authorized group's cycles and contributions.
 */
public without sharing class ChairmanDashboardService {
    private static final Integer DEFAULT_PAGE_SIZE = 25;
    private static final Integer MAX_PAGE_SIZE = 100;

    public class Overview {
        @AuraEnabled public Boolean isPlatformAdmin { get; set; }
        @AuraEnabled public Integer groupCount { get; set; }
        @AuraEnabled public Integer activeGroupCount { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalCollected { get; set; }
        @AuraEnabled public Decimal outstandingAmount { get; set; }
        @AuraEnabled public Decimal collectionRatePercent { get; set; }
        @AuraEnabled public List<GroupSummary> groups { get; set; }
        @AuraEnabled public List<TrendPoint> trend { get; set; }
    }

    public class GroupSummary {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String groupType { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
        @AuraEnabled public Integer memberCount { get; set; }
        @AuraEnabled public Integer activeCycleCount { get; set; }
        @AuraEnabled public Integer pendingContributionCount { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal collectedAmount { get; set; }
        @AuraEnabled public Decimal outstandingAmount { get; set; }
        @AuraEnabled public Decimal collectionRatePercent { get; set; }
    }

    public class TrendPoint {
        @AuraEnabled public Integer yearNumber { get; set; }
        @AuraEnabled public Integer monthNumber { get; set; }
        @AuraEnabled public String label { get; set; }
        @AuraEnabled public Decimal collected { get; set; }
    }

    public class FinancialSummary {
        @AuraEnabled public String scopeLabel { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalCollected { get; set; }
        @AuraEnabled public Decimal outstanding { get; set; }
        @AuraEnabled public Decimal collectionRatePercent { get; set; }
        @AuraEnabled public Decimal payoutsPaid { get; set; }
        @AuraEnabled public Decimal payoutsPending { get; set; }
        @AuraEnabled public Decimal payoutsReversed { get; set; }
    }

    public class CycleRow {
        @AuraEnabled public Id cycleId { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Date startDate { get; set; }
        @AuraEnabled public Date endDate { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String contributionFrequency { get; set; }
        @AuraEnabled public Decimal totalDue { get; set; }
        @AuraEnabled public Decimal totalCollected { get; set; }
        @AuraEnabled public Decimal outstanding { get; set; }
    }

    public class GroupDashboard {
        @AuraEnabled public GroupSummary group { get; set; }
        @AuraEnabled public FinancialSummary financials { get; set; }
        @AuraEnabled public List<TrendPoint> trend { get; set; }
        @AuraEnabled public List<CycleRow> cycles { get; set; }
        @AuraEnabled public List<PayoutRow> payouts { get; set; }
    }

    public class MemberRow {
        @AuraEnabled public Id membershipId { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Date joinDate { get; set; }
    }

    public class ContributionRow {
        @AuraEnabled public Id contributionId { get; set; }
        @AuraEnabled public String contributionNumber { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public Date dueDate { get; set; }
        @AuraEnabled public Date paidDate { get; set; }
        @AuraEnabled public Decimal amountDue { get; set; }
        @AuraEnabled public Decimal amountPaid { get; set; }
        @AuraEnabled public Decimal outstanding { get; set; }
        @AuraEnabled public String status { get; set; }
    }

    public class PaymentRow {
        @AuraEnabled public Id contributionId { get; set; }
        @AuraEnabled public String contributionNumber { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public Date paidDate { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String status { get; set; }
    }

    public class PayoutRow {
        @AuraEnabled public Id payoutId { get; set; }
        @AuraEnabled public String memberName { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Date paidDate { get; set; }
    }

    public class MemberPage {
        @AuraEnabled public List<MemberRow> rows { get; set; }
        @AuraEnabled public Integer totalRows { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
    }

    public class ContributionPage {
        @AuraEnabled public List<ContributionRow> rows { get; set; }
        @AuraEnabled public Integer totalRows { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
    }

    public class PaymentPage {
        @AuraEnabled public List<PaymentRow> rows { get; set; }
        @AuraEnabled public Integer totalRows { get; set; }
        @AuraEnabled public Integer pageNumber { get; set; }
        @AuraEnabled public Integer pageSize { get; set; }
    }

    private class Totals {
        Decimal due = 0;
        Decimal collected = 0;
        Decimal outstanding = 0;
        Integer pendingCount = 0;
    }

    public static Overview getOverview() {
        requireDashboardReadAccess();
        Boolean platformAdmin = FeatureManagement.checkPermission('Adashe_Platform_Admin');
        List<Savings_Group__c> groups;
        if (platformAdmin) {
            groups = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WITH SYSTEM_MODE
                ORDER BY Name
            ];
        } else {
            groups = [
                SELECT Id, Name, Group_Type__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Admin__c = :UserInfo.getUserId()
                WITH SYSTEM_MODE
                ORDER BY Name
            ];
        }

        Overview result = new Overview();
        result.isPlatformAdmin = platformAdmin;
        result.groupCount = groups.size();
        result.activeGroupCount = 0;
        result.memberCount = 0;
        result.activeCycleCount = 0;
        result.pendingContributionCount = 0;
        result.totalDue = 0;
        result.totalCollected = 0;
        result.outstandingAmount = 0;
        result.collectionRatePercent = 0;
        result.groups = new List<GroupSummary>();
        result.trend = emptyTrend();

        Set<Id> groupIds = new Set<Id>();
        Map<Id, GroupSummary> summaries = new Map<Id, GroupSummary>();
        Map<Id, Set<Id>> activeMembersByGroup = new Map<Id, Set<Id>>();
        for (Savings_Group__c groupRecord : groups) {
            groupIds.add(groupRecord.Id);
            GroupSummary summary = new GroupSummary();
            summary.groupId = groupRecord.Id;
            summary.groupName = groupRecord.Name;
            summary.groupType = groupRecord.Group_Type__c;
            summary.status = groupRecord.Status__c;
            summary.contributionAmount = groupRecord.Contribution_Amount__c;
            summary.frequency = groupRecord.Frequency__c;
            summary.memberCount = 0;
            summary.activeCycleCount = 0;
            summary.pendingContributionCount = 0;
            summary.totalDue = 0;
            summary.collectedAmount = 0;
            summary.outstandingAmount = 0;
            summary.collectionRatePercent = 0;
            summaries.put(groupRecord.Id, summary);
            result.groups.add(summary);
            activeMembersByGroup.put(groupRecord.Id, new Set<Id>());
            if (groupRecord.Status__c == 'Active') result.activeGroupCount++;
        }
        if (groupIds.isEmpty()) return result;

        List<Savings_Cycle__c> cycles = [
            SELECT Id, Savings_Group__c, Status__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
            WITH SYSTEM_MODE
        ];
        Set<Id> cycleIds = new Set<Id>();
        Map<Id, Id> groupByCycleId = new Map<Id, Id>();
        for (Savings_Cycle__c cycle : cycles) {
            cycleIds.add(cycle.Id);
            groupByCycleId.put(cycle.Id, cycle.Savings_Group__c);
            if (cycle.Status__c == 'Active') {
                summaries.get(cycle.Savings_Group__c).activeCycleCount++;
                result.activeCycleCount++;
            }
        }

        for (Membership__c membership : [
            SELECT Member__c, Savings_Group__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ]) {
            activeMembersByGroup.get(membership.Savings_Group__c).add(membership.Member__c);
        }
        Set<Id> allActiveMemberIds = new Set<Id>();
        for (Id groupId : activeMembersByGroup.keySet()) {
            summaries.get(groupId).memberCount = activeMembersByGroup.get(groupId).size();
            allActiveMemberIds.addAll(activeMembersByGroup.get(groupId));
        }
        result.memberCount = allActiveMemberIds.size();

        List<Contribution__c> contributions = getContributionFacts(cycleIds);
        Set<Id> reversedContributionIds = findReversedContributionIds(contributions);
        Map<Id, Totals> totalsByGroup = accumulateContributionTotals(
            contributions, groupByCycleId, reversedContributionIds
        );
        for (Id groupId : groupIds) {
            Totals totals = totalsByGroup.get(groupId);
            if (totals == null) continue;
            GroupSummary summary = summaries.get(groupId);
            summary.totalDue = totals.due;
            summary.collectedAmount = totals.collected;
            summary.outstandingAmount = totals.outstanding;
            summary.pendingContributionCount = totals.pendingCount;
            summary.collectionRatePercent = percentage(totals.collected, totals.due);
            result.totalDue += totals.due;
            result.totalCollected += totals.collected;
            result.outstandingAmount += totals.outstanding;
            result.pendingContributionCount += totals.pendingCount;
        }
        result.collectionRatePercent = percentage(result.totalCollected, result.totalDue);
        result.trend = makeTrend(contributions, reversedContributionIds);
        return result;
    }

    public static GroupDashboard getGroupDashboard(Id groupId) {
        Savings_Group__c groupRecord = authorizeAndGetGroup(groupId);
        Set<Id> groupIds = new Set<Id>{ groupRecord.Id };
        List<Savings_Cycle__c> cycles = getCyclesForGroups(groupIds);
        Set<Id> cycleIds = new Set<Id>();
        Map<Id, Id> groupByCycleId = new Map<Id, Id>();
        for (Savings_Cycle__c cycle : cycles) {
            cycleIds.add(cycle.Id);
            groupByCycleId.put(cycle.Id, groupRecord.Id);
        }
        List<Contribution__c> contributions = getContributionFacts(cycleIds);
        Set<Id> reversed = findReversedContributionIds(contributions);
        Totals totals = accumulateContributionTotals(contributions, groupByCycleId, reversed).get(groupRecord.Id);
        if (totals == null) totals = new Totals();

        GroupDashboard result = new GroupDashboard();
        result.group = makeGroupSummary(groupRecord, cycles, totals);
        result.financials = makeFinancialSummary(cycles, totals);
        result.trend = makeTrend(contributions, reversed);
        result.cycles = makeCycleRows(cycles, contributions, reversed);
        result.payouts = getPayoutRows(groupIds);
        return result;
    }

    public static MemberPage getMembers(Id groupId, Integer requestedPage, Integer requestedSize) {
        authorizeAndGetGroup(groupId);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        MemberPage result = new MemberPage();
        result.rows = new List<MemberRow>();
        result.totalRows = [
            SELECT COUNT()
            FROM Membership__c
            WHERE Savings_Group__c = :groupId
            WITH USER_MODE
        ];
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        List<Membership__c> membershipRecords = [
            SELECT Id, Member__c, Status__c, Join_Date__c
            FROM Membership__c
            WHERE Savings_Group__c = :groupId
            WITH USER_MODE
            ORDER BY Join_Date__c DESC, Id
            LIMIT :pageSize OFFSET :rowOffset
        ];
        Set<Id> memberIds = new Set<Id>();
        for (Membership__c membership : membershipRecords) memberIds.add(membership.Member__c);
        Map<Id, String> memberNames = new Map<Id, String>();
        if (!memberIds.isEmpty()) {
            // Group authorization above scopes this system-mode name lookup to
            // members of the one group the current chairman administers.
            for (Member__c member : [
                SELECT Id, Name FROM Member__c WHERE Id IN :memberIds WITH SYSTEM_MODE
            ]) memberNames.put(member.Id, member.Name);
        }
        for (Membership__c membership : membershipRecords) {
            MemberRow row = new MemberRow();
            row.membershipId = membership.Id;
            row.memberName = memberNames.get(membership.Member__c);
            row.status = membership.Status__c;
            row.joinDate = membership.Join_Date__c;
            result.rows.add(row);
        }
        return result;
    }

    public static ContributionPage getContributions(
        Id groupId, String requestedStatus, Integer requestedPage, Integer requestedSize
    ) {
        authorizeAndGetGroup(groupId);
        String statusFilter = normalizeContributionStatus(requestedStatus);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        Set<Id> cycleIds = cycleIdsForGroup(groupId);
        ContributionPage result = new ContributionPage();
        result.rows = new List<ContributionRow>();
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        result.totalRows = countContributions(cycleIds, statusFilter);
        if (cycleIds.isEmpty()) return result;

        String statusClause = statusFilter == 'All'
            ? '' : ' AND Status__c = \'' + String.escapeSingleQuotes(statusFilter) + '\'';
        String queryText = 'SELECT Id, Name, Membership__r.Member__r.Name, ' +
            'Savings_Cycle__r.Name, Due_Date__c, Paid_Date__c, Amount_Due__c, ' +
            'Amount_Paid__c, Status__c, Savings_Cycle__c ' +
            'FROM Contribution__c WHERE Savings_Cycle__c IN :cycleIds' +
            statusClause + ' WITH SYSTEM_MODE ORDER BY Due_Date__c DESC, Id ' +
            'LIMIT ' + pageSize + ' OFFSET ' + rowOffset;
        List<Contribution__c> records = Database.query(queryText);
        Set<Id> reversed = findReversedContributionIds(records);
        for (Contribution__c contribution : records) {
            ContributionRow row = new ContributionRow();
            row.contributionId = contribution.Id;
            row.contributionNumber = contribution.Name;
            row.memberName = contribution.Membership__r == null || contribution.Membership__r.Member__r == null
                ? 'Member unavailable' : contribution.Membership__r.Member__r.Name;
            row.cycleName = contribution.Savings_Cycle__r.Name;
            row.dueDate = contribution.Due_Date__c;
            row.paidDate = contribution.Paid_Date__c;
            row.amountDue = nz(contribution.Amount_Due__c);
            row.amountPaid = recordedPaidAmount(contribution, reversed);
            row.outstanding = contribution.Status__c == 'Waived'
                ? 0 : Math.max(row.amountDue - row.amountPaid, 0);
            row.status = reversed.contains(contribution.Id)
                ? 'Reversed payment' : contribution.Status__c;
            result.rows.add(row);
        }
        return result;
    }

    public static PaymentPage getPayments(Id groupId, Integer requestedPage, Integer requestedSize) {
        authorizeAndGetGroup(groupId);
        Integer pageSize = safePageSize(requestedSize);
        Integer pageNumber = safePage(requestedPage, pageSize);
        Integer rowOffset = pageNumber * pageSize;
        Set<Id> cycleIds = cycleIdsForGroup(groupId);
        PaymentPage result = new PaymentPage();
        result.rows = new List<PaymentRow>();
        result.pageNumber = pageNumber;
        result.pageSize = pageSize;
        result.totalRows = countPaymentContributions(cycleIds);
        if (cycleIds.isEmpty()) return result;

        List<Contribution__c> records = [
            SELECT Id, Name, Membership__r.Member__r.Name,
                   Savings_Cycle__r.Name, Paid_Date__c, Amount_Paid__c,
                   Status__c
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Amount_Paid__c > 0
              AND Paid_Date__c != null
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
            ORDER BY Paid_Date__c DESC, Id DESC
            LIMIT :pageSize OFFSET :rowOffset
        ];
        Set<Id> reversed = findReversedContributionIds(records);
        for (Contribution__c contribution : records) {
            PaymentRow row = new PaymentRow();
            row.contributionId = contribution.Id;
            row.contributionNumber = contribution.Name;
            row.memberName = contribution.Membership__r == null || contribution.Membership__r.Member__r == null
                ? 'Member unavailable' : contribution.Membership__r.Member__r.Name;
            row.cycleName = contribution.Savings_Cycle__r.Name;
            row.paidDate = contribution.Paid_Date__c;
            row.amount = recordedPaidAmount(contribution, reversed);
            row.status = reversed.contains(contribution.Id)
                ? 'Reversed payment' : contribution.Status__c;
            result.rows.add(row);
        }
        return result;
    }

    private static Savings_Group__c authorizeAndGetGroup(Id groupId) {
        requireDashboardReadAccess();
        GroupOperationAuthorization.requireAdministrator(groupId);
        List<Savings_Group__c> groups = [
            SELECT Id, Name, Group_Type__c, Status__c,
                   Contribution_Amount__c, Frequency__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (groups.isEmpty()) throw handled('This savings group is unavailable.');
        return groups[0];
    }

    private static void requireDashboardReadAccess() {
        if (!Schema.sObjectType.Savings_Group__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.isAccessible() ||
            !Schema.sObjectType.Member__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.isAccessible()) {
            throw handled('Your portal profile is missing read access required for this dashboard. Contact Adashe staff.');
        }
        if (!Schema.sObjectType.Savings_Group__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Admin__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Group_Type__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Contribution_Amount__c.isAccessible() ||
            !Schema.sObjectType.Savings_Group__c.fields.Frequency__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Member__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Savings_Group__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Membership__c.fields.Join_Date__c.isAccessible() ||
            !Schema.sObjectType.Member__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Name.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Savings_Group__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Start_Date__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.End_Date__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Contribution_Amount_Snapshot__c.isAccessible() ||
            !Schema.sObjectType.Savings_Cycle__c.fields.Contribution_Frequency_Snapshot__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Savings_Cycle__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Membership__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Amount_Due__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Amount_Paid__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Due_Date__c.isAccessible() ||
            !Schema.sObjectType.Contribution__c.fields.Paid_Date__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Total__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Savings_Cycle__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Membership__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Status__c.isAccessible() ||
            !Schema.sObjectType.Payout__c.fields.Paid_Date__c.isAccessible()) {
            throw handled('Your portal profile is missing field access required for this dashboard. Contact Adashe staff.');
        }
    }

    private static List<Savings_Cycle__c> getCyclesForGroups(Set<Id> groupIds) {
        if (groupIds.isEmpty()) return new List<Savings_Cycle__c>();
        return [
            SELECT Id, Name, Savings_Group__c, Status__c,
                   Start_Date__c, End_Date__c,
                   Contribution_Amount_Snapshot__c,
                   Contribution_Frequency_Snapshot__c
            FROM Savings_Cycle__c
            WHERE Savings_Group__c IN :groupIds
            WITH SYSTEM_MODE
            ORDER BY Start_Date__c DESC, Name
        ];
    }

    private static Set<Id> cycleIdsForGroup(Id groupId) {
        Set<Id> result = new Set<Id>();
        for (Savings_Cycle__c cycle : [
            SELECT Id FROM Savings_Cycle__c
            WHERE Savings_Group__c = :groupId
            WITH SYSTEM_MODE
        ]) result.add(cycle.Id);
        return result;
    }

    private static List<Contribution__c> getContributionFacts(Set<Id> cycleIds) {
        if (cycleIds.isEmpty()) return new List<Contribution__c>();
        return [
            SELECT Id, Savings_Cycle__c, Status__c, Amount_Due__c,
                   Amount_Paid__c, Due_Date__c, Paid_Date__c
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
        ];
    }

    private static Map<Id, Totals> accumulateContributionTotals(
        List<Contribution__c> contributions,
        Map<Id, Id> groupByCycleId,
        Set<Id> reversed
    ) {
        Map<Id, Totals> result = new Map<Id, Totals>();
        for (Contribution__c contribution : contributions) {
            Id groupId = groupByCycleId.get(contribution.Savings_Cycle__c);
            if (groupId == null) continue;
            if (!result.containsKey(groupId)) result.put(groupId, new Totals());
            if (contribution.Status__c == 'Waived') continue;
            Totals totals = result.get(groupId);
            Decimal due = nz(contribution.Amount_Due__c);
            Decimal paid = recordedPaidAmount(contribution, reversed);
            totals.due += due;
            totals.collected += paid;
            totals.outstanding += Math.max(due - paid, 0);
            if (contribution.Status__c == 'Pending' || contribution.Status__c == 'Late' ||
                reversed.contains(contribution.Id)) totals.pendingCount++;
        }
        return result;
    }

    private static Set<Id> findReversedContributionIds(List<Contribution__c> contributions) {
        Set<Id> result = new Set<Id>();
        if (contributions.isEmpty()) return result;
        Map<String, Id> contributionByReference = new Map<String, Id>();
        Set<String> references = new Set<String>();
        for (Contribution__c contribution : contributions) {
            String reference = 'CONTRIB-' + String.valueOf(contribution.Id);
            references.add(reference);
            contributionByReference.put(reference, contribution.Id);
        }
        Map<Id, Id> originalEntryToContribution = new Map<Id, Id>();
        for (Ledger_Entry__c entry : [
            SELECT Id, Reference__c
            FROM Ledger_Entry__c
            WHERE Reference__c IN :references
              AND Category__c = 'Contribution'
              AND Entry_Type__c = 'Debit'
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = contributionByReference.get(entry.Reference__c);
            if (contributionId != null) originalEntryToContribution.put(entry.Id, contributionId);
        }
        if (originalEntryToContribution.isEmpty()) return result;
        for (Ledger_Entry__c reversal : [
            SELECT Reversal_Of__c
            FROM Ledger_Entry__c
            WHERE Reversal_Of__c IN :originalEntryToContribution.keySet()
              AND Category__c = 'Reversal'
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = originalEntryToContribution.get(reversal.Reversal_Of__c);
            if (contributionId != null) result.add(contributionId);
        }
        return result;
    }

    private static Decimal recordedPaidAmount(
        Contribution__c contribution, Set<Id> reversed
    ) {
        if (reversed.contains(contribution.Id) || contribution.Paid_Date__c == null) return 0;
        return nz(contribution.Amount_Paid__c);
    }

    private static GroupSummary makeGroupSummary(
        Savings_Group__c groupRecord, List<Savings_Cycle__c> cycles, Totals totals
    ) {
        GroupSummary result = new GroupSummary();
        result.groupId = groupRecord.Id;
        result.groupName = groupRecord.Name;
        result.groupType = groupRecord.Group_Type__c;
        result.status = groupRecord.Status__c;
        result.contributionAmount = groupRecord.Contribution_Amount__c;
        result.frequency = groupRecord.Frequency__c;
        result.memberCount = activeMemberCount(groupRecord.Id);
        result.activeCycleCount = 0;
        for (Savings_Cycle__c cycle : cycles) if (cycle.Status__c == 'Active') result.activeCycleCount++;
        result.pendingContributionCount = totals.pendingCount;
        result.totalDue = totals.due;
        result.collectedAmount = totals.collected;
        result.outstandingAmount = totals.outstanding;
        result.collectionRatePercent = percentage(totals.collected, totals.due);
        return result;
    }

    private static Integer activeMemberCount(Id groupId) {
        Set<Id> memberIds = new Set<Id>();
        for (Membership__c membership : [
            SELECT Member__c FROM Membership__c
            WHERE Savings_Group__c = :groupId AND Status__c = 'Active'
            WITH SYSTEM_MODE
        ]) memberIds.add(membership.Member__c);
        return memberIds.size();
    }

    private static FinancialSummary makeFinancialSummary(
        List<Savings_Cycle__c> cycles, Totals totals
    ) {
        FinancialSummary result = new FinancialSummary();
        result.scopeLabel = 'All recorded cycles';
        result.totalDue = totals.due;
        result.totalCollected = totals.collected;
        result.outstanding = totals.outstanding;
        result.collectionRatePercent = percentage(totals.collected, totals.due);
        result.payoutsPaid = 0;
        result.payoutsPending = 0;
        result.payoutsReversed = 0;
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : cycles) cycleIds.add(cycle.Id);
        if (cycleIds.isEmpty()) return result;
        for (Payout__c payout : [
            SELECT Status__c, Total__c
            FROM Payout__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
        ]) {
            if (payout.Status__c == 'Paid') result.payoutsPaid += nz(payout.Total__c);
            else if (payout.Status__c == 'Pending') result.payoutsPending += nz(payout.Total__c);
            else if (payout.Status__c == 'Reversed') result.payoutsReversed += nz(payout.Total__c);
        }
        return result;
    }

    private static List<CycleRow> makeCycleRows(
        List<Savings_Cycle__c> cycles, List<Contribution__c> contributions,
        Set<Id> reversed
    ) {
        Map<Id, Totals> byCycle = new Map<Id, Totals>();
        for (Contribution__c contribution : contributions) {
            if (contribution.Status__c == 'Waived') continue;
            if (!byCycle.containsKey(contribution.Savings_Cycle__c)) byCycle.put(contribution.Savings_Cycle__c, new Totals());
            Totals totals = byCycle.get(contribution.Savings_Cycle__c);
            Decimal due = nz(contribution.Amount_Due__c);
            Decimal paid = recordedPaidAmount(contribution, reversed);
            totals.due += due;
            totals.collected += paid;
            totals.outstanding += Math.max(due - paid, 0);
        }
        List<CycleRow> rows = new List<CycleRow>();
        for (Savings_Cycle__c cycle : cycles) {
            CycleRow row = new CycleRow();
            row.cycleId = cycle.Id;
            row.cycleName = cycle.Name;
            row.status = cycle.Status__c;
            row.startDate = cycle.Start_Date__c;
            row.endDate = cycle.End_Date__c;
            row.contributionAmount = cycle.Contribution_Amount_Snapshot__c;
            row.contributionFrequency = cycle.Contribution_Frequency_Snapshot__c;
            Totals totals = byCycle.get(cycle.Id);
            row.totalDue = totals == null ? 0 : totals.due;
            row.totalCollected = totals == null ? 0 : totals.collected;
            row.outstanding = totals == null ? 0 : totals.outstanding;
            rows.add(row);
        }
        return rows;
    }

    private static List<PayoutRow> getPayoutRows(Set<Id> groupIds) {
        Set<Id> cycleIds = new Set<Id>();
        for (Savings_Cycle__c cycle : getCyclesForGroups(groupIds)) cycleIds.add(cycle.Id);
        List<PayoutRow> rows = new List<PayoutRow>();
        if (cycleIds.isEmpty()) return rows;
        for (Payout__c payout : [
            SELECT Id, Membership__r.Member__r.Name,
                   Savings_Cycle__r.Name, Total__c, Status__c, Paid_Date__c
            FROM Payout__c
            WHERE Savings_Cycle__c IN :cycleIds
            WITH SYSTEM_MODE
            ORDER BY Paid_Date__c DESC NULLS LAST, CreatedDate DESC
            LIMIT 100
        ]) {
            PayoutRow row = new PayoutRow();
            row.payoutId = payout.Id;
            row.memberName = payout.Membership__r == null || payout.Membership__r.Member__r == null
                ? 'Member unavailable' : payout.Membership__r.Member__r.Name;
            row.cycleName = payout.Savings_Cycle__r.Name;
            row.amount = nz(payout.Total__c);
            row.status = payout.Status__c;
            row.paidDate = payout.Paid_Date__c;
            rows.add(row);
        }
        return rows;
    }

    private static List<TrendPoint> makeTrend(
        List<Contribution__c> contributions, Set<Id> reversed
    ) {
        Date firstMonth = Date.today().toStartOfMonth().addMonths(-11);
        Map<String, Decimal> amounts = new Map<String, Decimal>();
        for (Contribution__c contribution : contributions) {
            if (contribution.Status__c == 'Waived' || contribution.Paid_Date__c == null ||
                recordedPaidAmount(contribution, reversed) <= 0 ||
                contribution.Paid_Date__c < firstMonth) continue;
            Date paidMonth = contribution.Paid_Date__c.toStartOfMonth();
            String key = String.valueOf(paidMonth.year()) + '-' + String.valueOf(paidMonth.month());
            amounts.put(key, nz(amounts.get(key)) + recordedPaidAmount(contribution, reversed));
        }
        List<TrendPoint> result = new List<TrendPoint>();
        for (Integer i = 0; i < 12; i++) {
            Date monthStart = firstMonth.addMonths(i);
            TrendPoint point = new TrendPoint();
            point.yearNumber = monthStart.year();
            point.monthNumber = monthStart.month();
            point.label = monthLabel(monthStart);
            point.collected = amounts.get(String.valueOf(monthStart.year()) + '-' + String.valueOf(monthStart.month()));
            if (point.collected == null) point.collected = 0;
            result.add(point);
        }
        return result;
    }

    private static List<TrendPoint> emptyTrend() {
        return makeTrend(new List<Contribution__c>(), new Set<Id>());
    }

    private static String monthLabel(Date monthStart) {
        List<String> monthNames = new List<String>{
            'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
            'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
        };
        return monthNames[monthStart.month() - 1] + ' ' + String.valueOf(monthStart.year());
    }

    private static Integer countContributions(Set<Id> cycleIds, String statusFilter) {
        if (cycleIds.isEmpty()) return 0;
        String statusClause = statusFilter == 'All'
            ? '' : ' AND Status__c = \'' + String.escapeSingleQuotes(statusFilter) + '\'';
        String queryText = 'SELECT COUNT() FROM Contribution__c ' +
            'WHERE Savings_Cycle__c IN :cycleIds' + statusClause + ' WITH SYSTEM_MODE';
        return (Integer)Database.countQuery(queryText);
    }

    private static Integer countPaymentContributions(Set<Id> cycleIds) {
        if (cycleIds.isEmpty()) return 0;
        return [
            SELECT COUNT()
            FROM Contribution__c
            WHERE Savings_Cycle__c IN :cycleIds
              AND Amount_Paid__c > 0
              AND Paid_Date__c != null
              AND Status__c != 'Waived'
            WITH SYSTEM_MODE
        ];
    }

    private static String normalizeContributionStatus(String requestedStatus) {
        if (String.isBlank(requestedStatus) || requestedStatus == 'All') return 'All';
        if (!new Set<String>{'Pending', 'Paid', 'Late', 'Waived'}.contains(requestedStatus)) {
            throw handled('Choose a supported contribution status.');
        }
        return requestedStatus;
    }

    private static Integer safePage(Integer requestedPage, Integer pageSize) {
        if (requestedPage == null || requestedPage < 0) return 0;
        // SOQL OFFSET supports values up to 2,000.
        Integer maximumPage = 2000 / pageSize;
        return Math.min(requestedPage, maximumPage);
    }

    private static Integer safePageSize(Integer requestedSize) {
        if (requestedSize == null || requestedSize <= 0) return DEFAULT_PAGE_SIZE;
        return Math.min(requestedSize, MAX_PAGE_SIZE);
    }

    private static Decimal percentage(Decimal numerator, Decimal denominator) {
        if (denominator == null || denominator <= 0) return 0;
        return (nz(numerator) * 100) / denominator;
    }

    private static Decimal nz(Decimal value) { return value == null ? 0 : value; }

    private static AuraHandledException handled(String message) {
        return new AuraHandledException(message);
    }
}
