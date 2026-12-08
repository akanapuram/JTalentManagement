import { LightningElement, wire } from 'lwc';
import getDashboard from '@salesforce/apex/TM_EmployeeHubService.getDashboard';

export default class TmEmployeeHome extends LightningElement {
    dash;
    isLoading = true;
    errorMessage;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home', href: '/', current: true },
            { label: 'Employment', href: '/employment', current: false },
            { label: 'Benefits', href: '/benefits', current: false },
            { label: 'Performance', href: '/performance', current: false },
            { label: 'Profile', href: '/profile', current: false }
        ]);
    }

    @wire(getDashboard)
    wiredDash({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.dash = {
                employeeName: data.employeeName,
                currentTitle: data.currentTitle || data.jobTitle,
                currentDepartment: data.currentDepartment || data.department,
                effectiveDate: data.effectiveDate,
                electionCount: data.electionCount,
                reviewCount: data.reviewCount
            };
        } else if (error) {
            this.errorMessage =
                error.body && error.body.message ? error.body.message : 'Sign in required.';
        }
    }

    get hasDash() {
        return !!this.dash;
    }
}
