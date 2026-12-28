import { LightningElement, wire } from 'lwc';
import getMemberDashboard
    from '@salesforce/apex/PortalDashboardController.getMemberDashboard';
import getMyEntries from '@salesforce/apex/WalletController.getMyEntries';
import getCurrentBalance from '@salesforce/apex/WalletController.getCurrentBalance';

export default class MemberPortalDashboard extends LightningElement {
    dashboard;
    error;
    loading = true;
    walletBalance = 0;
    recentEntries = [];

    @wire(getMemberDashboard)
    wiredDashboard({ data, error }) {
        this.loading = false;

        if (data) {
            this.dashboard = data;
            this.error = undefined;
        } else if (error) {
            this.dashboard = undefined;
            this.error = this.reduceError(error);
        }
    }

    @wire(getCurrentBalance)
    wiredBalance({ data }) {
        if (data !== undefined) this.walletBalance = data || 0;
    }

    @wire(getMyEntries)
    wiredRecentEntries({ data }) {
        if (data) this.recentEntries = data.slice(0, 5);
    }

    get hasRecentActivity() { return this.recentEntries.length > 0; }
    get formattedWalletBalance() { return this.formatCurrency(this.walletBalance); }

    get hasGroups() {
        return this.dashboard?.groups?.length > 0;
    }

    get hasCycles() {
        return this.dashboard?.cycles?.length > 0;
    }

    get hasPayouts() {
        return this.dashboard?.upcomingPayouts?.length > 0;
    }

    get formattedTotalDue() {
        return this.formatCurrency(this.dashboard?.totalDue);
    }

    get formattedTotalPaid() {
        return this.formatCurrency(this.dashboard?.totalPaid);
    }

    get formattedOutstanding() {
        return this.formatCurrency(this.dashboard?.outstandingAmount);
    }

    formatCurrency(value) {
        return new Intl.NumberFormat('en-NG', {
            style: 'currency',
            currency: 'NGN',
            maximumFractionDigits: 2
        }).format(value || 0);
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map(item => item.message).join(', ');
        }
        return error?.body?.message || error?.message || 'Unable to load your dashboard.';
    }
}
