namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Sales.Customer;

/// <summary>Test right for #409: the caller reads customers and cannot change them.</summary>
permissionset 97960 "Inv Price Cust Read"
{
    Assignable = true;
    Caption = 'Inventory price customer read', MaxLength = 30;
    Permissions =
        tabledata Customer = R;
}
