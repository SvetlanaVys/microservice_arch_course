package com.svysk.resource_processor.config;

import com.svysk.openapi.ApiClient;
import com.svysk.openapi.client.ResourcesApi;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.web.client.RestClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizeRequest;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientManager;

@Configuration
public class ResourceClientConfig {

    @Value("${resource-srv.url}")
    String url;

    @Bean
    @Qualifier("resourceRestClient")
    public RestClient resourceRestClient(
            @Qualifier("loadBalancedRestClientBuilder")
            RestClient.Builder restClientBuilder,
            OAuth2AuthorizedClientManager authorizedClientManager) {

        return restClientBuilder
                .baseUrl(url)
                .requestInterceptor((request, body, execution) -> {

                    OAuth2AuthorizeRequest authorizeRequest =
                            OAuth2AuthorizeRequest
                                    .withClientRegistrationId("keycloak")
                                    .principal("resource-processor")
                                    .build();

                    OAuth2AuthorizedClient authorizedClient =
                            authorizedClientManager.authorize(authorizeRequest);

                    if (authorizedClient == null) {
                        throw new IllegalStateException(
                                "Could not obtain access token from Keycloak"
                        );
                    }

                    request.getHeaders().setBearerAuth(
                            authorizedClient.getAccessToken().getTokenValue()
                    );

                    return execution.execute(request, body);
                })
                .build();
    }

    @Bean
    @Qualifier("resourceRestClient")
    public ApiClient resourceApiClient(
            @Qualifier("resourceRestClient") RestClient restClient) {

        ApiClient apiClient = new ApiClient(restClient);
        apiClient.setBasePath(url);

        return apiClient;
    }

    @Bean
    public ResourcesApi resourcesApi(
            @Qualifier("resourceRestClient") ApiClient apiClient) {
        return new ResourcesApi(apiClient);
    }
}
