namespace Origo.Bifrost.Inventory.Test;

using Microsoft.Finance.GeneralLedger.Account;
using Microsoft.Foundation.UOM;
using Microsoft.Inventory.Item;
using Microsoft.Pricing.PriceList;
using Microsoft.Projects.Resources.Resource;

/// <summary>Test caller for #361 who maintains price lists and only reads the products.</summary>
permissionset 97926 "Inv Price Prod User"
{
    Assignable = true;
    Caption = 'Inventory price product user', MaxLength = 30;
    Permissions =
        tabledata "G/L Account" = R,
        tabledata Item = R,
        tabledata "Item Discount Group" = R,
        tabledata "Item Unit of Measure" = R,
        tabledata "Price List Header" = RIMD,
        tabledata "Price List Line" = RIMD,
        tabledata Resource = R,
        tabledata "Resource Group" = R,
        tabledata "Unit of Measure" = R;
}
