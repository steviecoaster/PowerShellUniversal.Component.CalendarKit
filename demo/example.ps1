$appParameters = @{
    Title = 'User-group meetings'
    Content = {
        $meetingDate = (Get-Date).Date.AddDays(7).AddHours(18)
        $cardParameters = @{
            Title = 'Next user-group meeting.'
            Content = {
                $dateParameters = @{
                    Text = $meetingDate.ToString('dddd, MMMM d, yyyy h:mm tt')
                    Variant = 'h6'
                }
                New-UDTypography @dateParameters
                $descriptionParameters = @{
                    Text = 'Creating custom components in PowerShell Universal: start with native controls, then build a React-backed calendar.'
                    Variant = 'body1'
                }
                New-UDTypography @descriptionParameters

                $buttonParameters = @{
                    Id = 'meeting-details'
                    Text = 'View details'
                    OnClick = {
                        $modalParameters = @{
                            Header = {
                                $headingParameters = @{ Text = 'Creating custom components'; Variant = 'h6' }
                                New-UDTypography @headingParameters
                            }
                            Content = {
                                $detailsParameters = @{
                                    Text = 'Start by composing native PSU controls into a reusable PowerShell function. Then explore how to wrap a React library and connect it to an authenticated API.'
                                    Variant = 'body1'
                                }
                                New-UDTypography @detailsParameters
                                $noteParameters = @{
                                    Text = 'Bring your questions. No React experience is required.'
                                    Variant = 'body2'
                                }
                                New-UDTypography @noteParameters
                            }
                            Footer = {
                                $closeParameters = @{
                                    Text = 'Close'
                                    OnClick = { Hide-UDModal }
                                }
                                New-UDButton @closeParameters
                            }
                        }
                        Show-UDModal @modalParameters
                    }
                }
                New-UDButton @buttonParameters
            }
        }
        New-UDCard @cardParameters
    }
}
New-UDApp @appParameters
