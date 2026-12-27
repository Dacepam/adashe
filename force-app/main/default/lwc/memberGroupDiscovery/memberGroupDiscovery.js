import { LightningElement } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getDiscoverableGroups from '@salesforce/apex/MemberGroupDiscoveryController.getDiscoverableGroups';
import getMyJoinRequests from '@salesforce/apex/MemberGroupDiscoveryController.getMyJoinRequests';
import submitJoinRequest from '@salesforce/apex/MemberGroupDiscoveryController.submitJoinRequest';

const PAGE_SIZE = 12;

export default class MemberGroupDiscovery extends LightningElement {
    groups = [];
    requests = [];
    searchTerm = '';
    pageNumber = 1;
    totalCount = 0;
    isLoading = false;
    isSubmitting = false;
    errorMessage;
    showMessageDialog = false;
    selectedGroupId;
    selectedGroupName;
    requestMessage = '';
    searchTimer;

    connectedCallback() {
        this.loadGroups();
        this.loadRequests();
    }

    disconnectedCallback() {
        window.clearTimeout(this.searchTimer);
    }

    get hasGroups() { return this.groups.length > 0; }
    get totalPages() { return Math.max(1, Math.ceil(this.totalCount / PAGE_SIZE)); }
    get hasRequests() { return this.requests.length > 0; }
    get isFirstPage() { return this.pageNumber <= 1; }
    get isLastPage() { return this.pageNumber * PAGE_SIZE >= this.totalCount; }

    async loadGroups() {
        this.isLoading = true;
        this.errorMessage = undefined;
        try {
            const result = await getDiscoverableGroups({
                searchTerm: this.searchTerm,
                pageNumber: this.pageNumber,
                pageSize: PAGE_SIZE
            });
            this.totalCount = result.totalCount;
            this.groups = (result.groups || []).map(group => ({
                ...group,
                contributionDisplay: group.contributionAmount == null
                    ? 'Not specified'
                    : new Intl.NumberFormat(undefined, {
                        style: 'currency', currency: 'NGN', maximumFractionDigits: 2
                    }).format(group.contributionAmount)
            }));
        } catch (error) {
            this.errorMessage = this.reduceError(error);
            this.groups = [];
        } finally {
            this.isLoading = false;
        }
    }

    async loadRequests() {
        try {
            const rows = await getMyJoinRequests();
            this.requests = (rows || []).map(row => ({
                ...row,
                submittedDisplay: row.submittedAt
                    ? new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' }).format(new Date(row.submittedAt))
                    : ''
            }));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Unable to load requests',
                message: this.reduceError(error),
                variant: 'error'
            }));
        }
    }

    handleSearchChange(event) {
        this.searchTerm = event.target.value;
        this.pageNumber = 1;
        window.clearTimeout(this.searchTimer);
        this.searchTimer = window.setTimeout(() => this.loadGroups(), 300);
    }

    previousPage() {
        if (!this.isFirstPage) {
            this.pageNumber -= 1;
            this.loadGroups();
        }
    }

    nextPage() {
        if (!this.isLastPage) {
            this.pageNumber += 1;
            this.loadGroups();
        }
    }

    handleRequestJoin(event) {
        this.selectedGroupId = event.currentTarget.dataset.groupId;
        const selected = this.groups.find(group => group.groupId === this.selectedGroupId);
        this.selectedGroupName = selected ? selected.groupName : 'selected group';
        this.requestMessage = '';
        this.showMessageDialog = true;
    }

    handleMessageChange(event) { this.requestMessage = event.target.value; }
    closeDialog() { this.showMessageDialog = false; }

    async submitRequest() {
        this.isSubmitting = true;
        try {
            await submitJoinRequest({
                groupId: this.selectedGroupId,
                requestMessage: this.requestMessage
            });
            this.showMessageDialog = false;
            this.dispatchEvent(new ShowToastEvent({
                title: 'Request submitted',
                message: 'Your join request has been sent to the group for review.',
                variant: 'success'
            }));
            await Promise.all([this.loadGroups(), this.loadRequests()]);
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({
                title: 'Request not submitted',
                message: this.reduceError(error),
                variant: 'error'
            }));
        } finally {
            this.isSubmitting = false;
        }
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) return error.body.map(item => item.message).join(', ');
        return error?.body?.message || error?.message || 'An unexpected error occurred.';
    }
}