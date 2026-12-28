namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Inventory.Item;
using Microsoft.Manufacturing.StandardCost;

/// <summary>Test caller rights for #351: read standard cost wksh.</summary>
permissionset 97948 "Inv Ref2 StdCost"
{
    Assignable = true;
    Caption = 'Inventory read standard cost w', MaxLength = 30;
    Permissions =
        tabledata "Standard Cost Worksheet Name" = R,
        tabledata "Standard Cost Worksheet" = R,
        tabledata "Item" = R;
}
