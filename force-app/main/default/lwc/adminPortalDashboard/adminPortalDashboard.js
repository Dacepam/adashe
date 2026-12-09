import { LightningElement, wire } from 'lwc';
import getAdminDashboard
    from '@salesforce/apex/PortalDashboardController.getAdminDashboard';

export default class AdminPortalDashboard extends LightningElement {
    dashboard;
    error;
    loading = true;

    @wire(getAdminDashboard)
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

    get hasGroups() {
        return this.dashboard?.groups?.length > 0;
    }

    get outstandingAmount() {
        return new Intl.NumberFormat('en-NG', {
            style: 'currency',
            currency: 'NGN',
            maximumFractionDigits: 2
        }).format(this.dashboard?.outstandingContributionAmount || 0);
    }

    get accessLabel() {
        return this.dashboard?.isPlatformAdmin
            ? 'Platform Administrator'
            : 'Group Administrator';
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) {
            return error.body.map(item => item.message).join(', ');
        }
        return error?.body?.message || error?.message || 'Unable to load administrator dashboard.';
    }
}
