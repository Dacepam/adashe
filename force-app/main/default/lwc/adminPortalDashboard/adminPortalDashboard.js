import { LightningElement, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getChairmanOverview
    from '@salesforce/apex/PortalDashboardController.getChairmanOverview';
import getChairmanGroupDashboard
    from '@salesforce/apex/PortalDashboardController.getChairmanGroupDashboard';
import getChairmanMembers
    from '@salesforce/apex/PortalDashboardController.getChairmanMembers';
import getChairmanContributions
    from '@salesforce/apex/PortalDashboardController.getChairmanContributions';
import getChairmanPayments
    from '@salesforce/apex/PortalDashboardController.getChairmanPayments';

const PAGE_SIZE = 25;

export default class AdminPortalDashboard extends LightningElement {
    overview;
    wiredOverviewResult;
    groupDashboard;
    selectedGroupId;
    activeTab = 'overview';
    loading = true;
    sectionLoading = false;
    error;
    sectionError;
    memberPage;
    contributionPage;
    paymentPage;
    memberPageNumber = 0;
    contributionPageNumber = 0;
    paymentPageNumber = 0;
    contributionStatus = 'All';

    contributionStatusOptions = [
        { label: 'All contributions', value: 'All' },
        { label: 'Pending', value: 'Pending' },
        { label: 'Late', value: 'Late' },
        { label: 'Paid', value: 'Paid' },
        { label: 'Waived', value: 'Waived' }
    ];

    @wire(getChairmanOverview)
    wiredOverview(result) {
        this.wiredOverviewResult = result;
        this.loading = false;
        if (result.data) {
            this.overview = result.data;
            this.error = undefined;
        } else if (result.error) {
            this.overview = undefined;
            this.error = this.reduceError(result.error);
        }
    }

    get hasGroups() {
        return (this.overview?.groups?.length || 0) > 0;
    }

    get isOverview() {
        return !this.selectedGroupId;
    }

    get isChairmanMode() {
        return !this.overview?.isPlatformAdmin;
    }

    get accessLabel() {
        return this.overview?.isPlatformAdmin ? 'Platform Administrator' : 'Group Chairman';
    }

    get formattedCollected() {
        return this.currency(this.overview?.totalCollected);
    }

    get formattedOutstanding() {
        return this.currency(this.overview?.outstandingAmount);
    }

    get collectionRate() {
        return `${(this.overview?.collectionRatePercent || 0).toFixed(1)}%`;
    }

    get groupCards() {
        return (this.overview?.groups || []).map((group) => ({
            ...group,
            formattedCollected: this.currency(group.collectedAmount),
            formattedOutstanding: this.currency(group.outstandingAmount),
            collectionRate: `${(group.collectionRatePercent || 0).toFixed(1)}%`
        }));
    }

    get overviewTrend() {
        return this.toChartPoints(this.overview?.trend || []);
    }

    get groupTrend() {
        return this.toChartPoints(this.groupDashboard?.trend || []);
    }

    get hasTrendData() {
        return this.overviewTrend.some((point) => point.collected !== 0);
    }

    get hasGroupTrendData() {
        return this.groupTrend.some((point) => point.collected !== 0);
    }

    get showOverview() { return this.activeTab === 'overview'; }
    get showMembers() { return this.activeTab === 'members'; }
    get showContributions() { return this.activeTab === 'contributions'; }
    get showPayments() { return this.activeTab === 'payments'; }
    get showFinancials() { return this.activeTab === 'financials'; }
    get showCycles() { return this.activeTab === 'cycles'; }
    get hasMembers() { return (this.memberPage?.rows?.length || 0) > 0; }
    get hasContributions() { return (this.contributionPage?.rows?.length || 0) > 0; }
    get hasPayments() { return (this.paymentPage?.rows?.length || 0) > 0; }
    get hasCycles() { return (this.groupDashboard?.cycles?.length || 0) > 0; }
    get hasPayouts() { return (this.groupDashboard?.payouts?.length || 0) > 0; }

    get memberPageLabel() { return this.pageLabel(this.memberPage, this.memberPageNumber); }
    get contributionPageLabel() { return this.pageLabel(this.contributionPage, this.contributionPageNumber); }
    get paymentPageLabel() { return this.pageLabel(this.paymentPage, this.paymentPageNumber); }
    get memberPreviousDisabled() { return this.memberPageNumber <= 0 || this.sectionLoading; }
    get contributionPreviousDisabled() { return this.contributionPageNumber <= 0 || this.sectionLoading; }
    get paymentPreviousDisabled() { return this.paymentPageNumber <= 0 || this.sectionLoading; }
    get memberNextDisabled() { return !this.hasNext(this.memberPage, this.memberPageNumber) || this.sectionLoading; }
    get contributionNextDisabled() { return !this.hasNext(this.contributionPage, this.contributionPageNumber) || this.sectionLoading; }
    get paymentNextDisabled() { return !this.hasNext(this.paymentPage, this.paymentPageNumber) || this.sectionLoading; }

    get overviewTabClass() { return this.tabClass('overview'); }
    get membersTabClass() { return this.tabClass('members'); }
    get contributionsTabClass() { return this.tabClass('contributions'); }
    get paymentsTabClass() { return this.tabClass('payments'); }
    get financialsTabClass() { return this.tabClass('financials'); }
    get cyclesTabClass() { return this.tabClass('cycles'); }

    async handleOpenGroup(event) {
        const groupId = event.currentTarget.dataset.groupId;
        if (!groupId) return;
        this.selectedGroupId = groupId;
        this.activeTab = 'overview';
        this.groupDashboard = undefined;
        this.sectionError = undefined;
        this.sectionLoading = true;
        try {
            this.groupDashboard = await getChairmanGroupDashboard({ groupId });
        } catch (error) {
            this.groupDashboard = undefined;
            this.sectionError = this.reduceError(error);
        } finally {
            this.sectionLoading = false;
        }
    }

    handleBackToOverview() {
        this.selectedGroupId = undefined;
        this.groupDashboard = undefined;
        this.memberPage = undefined;
        this.contributionPage = undefined;
        this.paymentPage = undefined;
        this.sectionError = undefined;
        this.refreshOverview();
    }

    async handleTab(event) {
        const tab = event.currentTarget.dataset.tab;
        if (!tab || tab === this.activeTab) return;
        this.activeTab = tab;
        this.sectionError = undefined;
        if (tab === 'members' && !this.memberPage) await this.loadMembers(0);
        if (tab === 'contributions' && !this.contributionPage) await this.loadContributions(0);
        if (tab === 'payments' && !this.paymentPage) await this.loadPayments(0);
    }

    async handleContributionStatus(event) {
        this.contributionStatus = event.detail.value;
        this.contributionPageNumber = 0;
        await this.loadContributions(0);
    }

    async handlePrevious(event) {
        const kind = event.currentTarget.dataset.kind;
        const nextPage = Math.max(0, this.pageNumber(kind) - 1);
        await this.loadPage(kind, nextPage);
    }

    async handleNext(event) {
        const kind = event.currentTarget.dataset.kind;
        await this.loadPage(kind, this.pageNumber(kind) + 1);
    }

    async handleRefresh() {
        this.sectionError = undefined;
        if (this.selectedGroupId) {
            const activeTab = this.activeTab;
            await this.handleOpenGroup({
                currentTarget: { dataset: { groupId: this.selectedGroupId } }
            });
            this.activeTab = activeTab;
            if (activeTab === 'members') await this.loadMembers(this.memberPageNumber);
            if (activeTab === 'contributions') await this.loadContributions(this.contributionPageNumber);
            if (activeTab === 'payments') await this.loadPayments(this.paymentPageNumber);
        } else {
            await this.refreshOverview();
        }
    }

    async refreshOverview() {
        this.loading = true;
        try {
            await refreshApex(this.wiredOverviewResult);
        } catch (error) {
            this.error = this.reduceError(error);
        } finally {
            this.loading = false;
        }
    }

    async loadPage(kind, pageNumber) {
        if (kind === 'members') return this.loadMembers(pageNumber);
        if (kind === 'contributions') return this.loadContributions(pageNumber);
        if (kind === 'payments') return this.loadPayments(pageNumber);
        return undefined;
    }

    async loadMembers(pageNumber) {
        this.sectionLoading = true;
        this.sectionError = undefined;
        try {
            this.memberPage = await getChairmanMembers({
                groupId: this.selectedGroupId, pageNumber, pageSize: PAGE_SIZE
            });
            this.memberPageNumber = this.memberPage.pageNumber;
        } catch (error) {
            this.sectionError = this.reduceError(error);
        } finally { this.sectionLoading = false; }
    }

    async loadContributions(pageNumber) {
        this.sectionLoading = true;
        this.sectionError = undefined;
        try {
            this.contributionPage = await getChairmanContributions({
                groupId: this.selectedGroupId, status: this.contributionStatus,
                pageNumber, pageSize: PAGE_SIZE
            });
            this.contributionPageNumber = this.contributionPage.pageNumber;
        } catch (error) {
            this.sectionError = this.reduceError(error);
        } finally { this.sectionLoading = false; }
    }

    async loadPayments(pageNumber) {
        this.sectionLoading = true;
        this.sectionError = undefined;
        try {
            this.paymentPage = await getChairmanPayments({
                groupId: this.selectedGroupId, pageNumber, pageSize: PAGE_SIZE
            });
            this.paymentPageNumber = this.paymentPage.pageNumber;
        } catch (error) {
            this.sectionError = this.reduceError(error);
        } finally { this.sectionLoading = false; }
    }

    pageNumber(kind) {
        if (kind === 'members') return this.memberPageNumber;
        if (kind === 'contributions') return this.contributionPageNumber;
        return this.paymentPageNumber;
    }

    pageLabel(page, pageNumber) {
        if (!page?.totalRows) return 'No records';
        const first = pageNumber * page.pageSize + 1;
        const last = Math.min(first + page.pageSize - 1, page.totalRows);
        return `${first}–${last} of ${page.totalRows}`;
    }

    hasNext(page, pageNumber) {
        return Boolean(page && (pageNumber + 1) * page.pageSize < page.totalRows);
    }

    tabClass(tab) {
        return this.activeTab === tab ? 'section-tab section-tab_active' : 'section-tab';
    }

    toChartPoints(points) {
        const maxAbsolute = Math.max(
            0, ...points.map((point) => Math.abs(Number(point.collected) || 0))
        );
        return points.map((point) => {
            const collected = Number(point.collected) || 0;
            const height = maxAbsolute > 0
                ? Math.max(4, (Math.abs(collected) / maxAbsolute) * 48) : 0;
            return {
                ...point,
                collected,
                formattedCollected: this.currency(collected),
                barClass: collected < 0
                    ? 'chart-bar chart-bar_negative' : 'chart-bar',
                style: `height:${height}%;`,
                accessibleLabel: `${point.label}: ${this.currency(collected)} net collections`
            };
        });
    }

    currency(value) {
        return new Intl.NumberFormat('en-NG', {
            style: 'currency', currency: 'NGN', maximumFractionDigits: 2
        }).format(Number(value) || 0);
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) return error.body.map((item) => item.message).join(', ');
        return error?.body?.message || error?.message || 'Unable to load this dashboard section.';
    }
}
